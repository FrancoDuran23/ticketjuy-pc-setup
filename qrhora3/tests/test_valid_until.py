"""Hora límite del QR por tanda ("Válida hasta"): resolución contra la noche, API de gestión, pública y puerta."""
from datetime import datetime, time, timedelta, timezone as dt_timezone
from unittest import mock

from django.contrib.auth import get_user_model
from django.test import SimpleTestCase, TestCase
from django.urls import reverse
from django.utils import timezone

from .models import Event, Membership, Ticket, TicketType, Venue
from .night import JUJUY, format_hhmm, night_date, parse_hhmm, resolve_valid_until
from .qr import sign_ticket
from .test_door import PASSWORD, make_ticket, make_user, make_venue
from .test_manage import auth, create_token, event_payload


def local(year, month, day, hour, minute=0):
    return datetime(year, month, day, hour, minute, tzinfo=JUJUY)


# Fiesta del viernes 11/12/2026. Abre el viernes 23:00 o, lo más común, el sábado 01:00: es la misma noche.
FRIDAY_23 = local(2026, 12, 11, 23)
SATURDAY_01 = local(2026, 12, 12, 1)


class NightResolutionTests(SimpleTestCase):
    def test_night_of_an_event(self):
        self.assertEqual(night_date(FRIDAY_23).isoformat(), "2026-12-11")
        self.assertEqual(night_date(SATURDAY_01).isoformat(), "2026-12-11")  # abre antes de las 08:00: noche anterior
        self.assertEqual(night_date(local(2026, 12, 12, 7, 59)).isoformat(), "2026-12-11")
        self.assertEqual(night_date(local(2026, 12, 12, 8)).isoformat(), "2026-12-12")
        # Funciona igual con el instante en UTC (como lo guarda la base).
        self.assertEqual(night_date(SATURDAY_01.astimezone(dt_timezone.utc)).isoformat(), "2026-12-11")

    def test_cutoff_times_cross_midnight_for_both_start_times(self):
        cases = [
            # (hora límite, resultado esperado)
            ("02:00", local(2026, 12, 12, 2)),    # el sábado de madrugada, no el viernes
            ("06:00", local(2026, 12, 12, 6)),
            ("07:59", local(2026, 12, 12, 7, 59)),
            ("08:00", local(2026, 12, 11, 8)),    # de las 08:00 en adelante cae el mismo día de la noche
            ("23:30", local(2026, 12, 11, 23, 30)),
            ("00:00", local(2026, 12, 12, 0)),
        ]
        for starts_at in (FRIDAY_23, SATURDAY_01):
            for hhmm, expected in cases:
                with self.subTest(starts=starts_at.isoformat(), hhmm=hhmm):
                    result = resolve_valid_until(starts_at, parse_hhmm(hhmm))
                    self.assertEqual(result, expected)
                    self.assertEqual(result.utcoffset(), timedelta(hours=-3))

    def test_no_limit_means_none(self):
        self.assertIsNone(resolve_valid_until(FRIDAY_23, None))
        self.assertIsNone(format_hhmm(None))

    def test_resolution_follows_the_event_date(self):
        # Si la fecha se mueve una semana, el límite se mueve con ella.
        moved = SATURDAY_01 + timedelta(days=7)
        self.assertEqual(resolve_valid_until(moved, time(2, 0)), local(2026, 12, 19, 2))

    def test_month_and_year_boundaries(self):
        self.assertEqual(resolve_valid_until(local(2027, 1, 1, 1), time(2, 0)), local(2027, 1, 1, 2))
        self.assertEqual(resolve_valid_until(local(2026, 12, 31, 23), time(2, 0)), local(2027, 1, 1, 2))
        self.assertEqual(resolve_valid_until(local(2027, 3, 1, 1), time(23, 30)), local(2027, 2, 28, 23, 30))

    def test_parse_hhmm(self):
        self.assertEqual(parse_hhmm("02:00"), time(2, 0))
        self.assertEqual(parse_hhmm("23:59"), time(23, 59))
        for bad in ["2:00", "02:00:00", "24:00", "02:60", "", "mañana", "02-00", None, 2, 2.5, True, ["02:00"]]:
            self.assertIsNone(parse_hhmm(bad), bad)


class ManageValidUntilTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.venue = Venue.objects.create(slug="moon", name="Moon", is_active=True)
        cls.admin = get_user_model().objects.create_user(username="dueno@moon.com", email="dueno@moon.com")
        Membership.objects.create(venue=cls.venue, user=cls.admin, role=Membership.Role.ADMIN)
        cls.key = create_token(cls.admin)

    def url(self, event=None):
        if event is None:
            return reverse("manage-event-list", args=["moon"])
        return reverse("manage-event-detail", args=["moon", event])

    def post(self, **overrides):
        return self.client.post(self.url(), event_payload(**overrides), content_type="application/json", headers=auth(self.key))

    def patch(self, event, tickets):
        return self.client.patch(
            self.url(event), {"ticketTypes": tickets}, content_type="application/json", headers=auth(self.key),
        )

    def starts_friday_night(self, hour_local=23):
        # Viernes 25/12/2026 23:00 o sábado 26/12 01:00 (hora de Jujuy), siempre a futuro.
        base = local(2026, 12, 25, 23) if hour_local == 23 else local(2026, 12, 26, 1)
        return base.isoformat()

    def test_create_with_and_without_a_limit(self):
        response = self.post(
            startsAt=self.starts_friday_night(1),
            ticketTypes=[
                {"name": "Free", "price": 0, "capacity": 50, "validUntilTime": "02:00"},
                {"name": "General", "price": 5000, "capacity": 100},
            ],
        )
        self.assertEqual(response.status_code, 201, response.content)
        free, general = response.json()["event"]["ticketTypes"]
        self.assertEqual((free["validUntilTime"], free["validUntil"]), ("02:00", "2026-12-26T02:00:00-03:00"))
        self.assertEqual((general["validUntilTime"], general["validUntil"]), (None, None))
        self.assertEqual(TicketType.objects.get(name="Free").valid_until_time, time(2, 0))
        self.assertIsNone(TicketType.objects.get(name="General").valid_until_time)

    def test_before_the_night_ends_vs_same_evening(self):
        response = self.post(
            startsAt=self.starts_friday_night(23),
            ticketTypes=[
                {"name": "A", "price": 0, "capacity": 5, "validUntilTime": "23:30"},
                {"name": "B", "price": 0, "capacity": 5, "validUntilTime": "06:00"},
            ],
        )
        a, b = response.json()["event"]["ticketTypes"]
        self.assertEqual(a["validUntil"], "2026-12-25T23:30:00-03:00")
        self.assertEqual(b["validUntil"], "2026-12-26T06:00:00-03:00")

    def test_patch_sets_changes_and_clears_the_limit(self):
        slug = self.post().json()["event"]["slug"]
        for sent, expected in [("02:00", "02:00"), ("06:30", "06:30"), (None, None), ("02:00", "02:00"), ("", None)]:
            response = self.patch(slug, [{"slug": "general-1", "validUntilTime": sent}])
            self.assertEqual(response.status_code, 200, response.content)
            self.assertEqual(response.json()["event"]["ticketTypes"][0]["validUntilTime"], expected)
        # Un PATCH sin el campo no lo toca.
        self.patch(slug, [{"slug": "general-1", "validUntilTime": "03:00"}])
        response = self.patch(slug, [{"slug": "general-1", "price": 0}])
        self.assertEqual(response.json()["event"]["ticketTypes"][0]["validUntilTime"], "03:00")
        self.assertEqual(response.json()["event"]["ticketTypes"][0]["price"], 0.0)

    def test_moving_the_event_moves_the_resolved_limit(self):
        slug = self.post(
            startsAt=self.starts_friday_night(1), ticketTypes=[{"name": "F", "price": 0, "capacity": 5, "validUntilTime": "02:00"}],
        ).json()["event"]["slug"]
        response = self.client.patch(
            self.url(slug), {"startsAt": local(2027, 1, 9, 1).isoformat()},
            content_type="application/json", headers=auth(self.key),
        )
        self.assertEqual(response.json()["event"]["ticketTypes"][0]["validUntil"], "2027-01-09T02:00:00-03:00")

    def test_invalid_values_are_rejected(self):
        slug = self.post().json()["event"]["slug"]
        for bad in ["25:00", "2:00", "02:00:00", "abc", 2, True, ["02:00"], "02:60"]:
            created = self.post(ticketTypes=[{"name": "G", "price": 0, "capacity": 5, "validUntilTime": bad}])
            self.assertEqual((created.status_code, created.json()), (400, {"error": "invalid_valid_until_time"}), bad)
            patched = self.patch(slug, [{"slug": "general-1", "validUntilTime": bad}])
            self.assertEqual((patched.status_code, patched.json()), (400, {"error": "invalid_valid_until_time"}), bad)
        self.assertIsNone(TicketType.objects.get(slug="general-1").valid_until_time)

    def test_new_tanda_added_by_patch_can_carry_a_limit(self):
        slug = self.post(startsAt=self.starts_friday_night(1)).json()["event"]["slug"]
        response = self.patch(slug, [{"name": "Free", "price": 0, "capacity": 20, "validUntilTime": "01:30"}])
        self.assertEqual(response.status_code, 200, response.content)
        tickets = {t["name"]: t for t in response.json()["event"]["ticketTypes"]}
        self.assertEqual(tickets["Free"]["validUntil"], "2026-12-26T01:30:00-03:00")

    def test_public_event_and_order_expose_the_limit(self):
        slug = self.post(
            startsAt=self.starts_friday_night(1),
            ticketTypes=[
                {"name": "Free", "price": 0, "capacity": 50, "validUntilTime": "02:00"},
                {"name": "General", "price": 5000, "capacity": 100},
            ],
        ).json()["event"]["slug"]
        Event.objects.filter(slug=slug).update(is_published=True)
        response = self.client.get(reverse("event-detail", args=["moon", slug]))
        free, general = response.json()["event"]["ticketTypes"]
        self.assertEqual((free["validUntilTime"], free["validUntil"]), ("02:00", "2026-12-26T02:00:00-03:00"))
        self.assertEqual((general["validUntilTime"], general["validUntil"]), (None, None))
        listing = self.client.get(reverse("event-list", args=["moon"])).json()["events"][0]["ticketTypes"]
        self.assertEqual(listing[0]["validUntil"], "2026-12-26T02:00:00-03:00")

        # Pedido gratis: las entradas salen al toque y cada una trae su límite.
        order = self.client.post(
            f"/api/v1/venues/moon/events/{slug}/orders/",
            {"email": "free@example.com", "name": "Free Person", "items": [{"ticketTypeId": "general-1", "quantity": 1}]},
            content_type="application/json", headers={"Idempotency-Key": "7d4e3d9e-2f07-4a1e-9a5f-0b3b3a6a9c10"},
        )
        self.assertEqual(order.status_code, 201, order.content)
        # general-1 es la tanda con límite (la primera que se creó).
        ticket = order.json()["order"]["tickets"][0]
        self.assertEqual(ticket["ticketTypeName"], "Free")
        self.assertEqual(ticket["validUntil"], "2026-12-26T02:00:00-03:00")


class DoorValidUntilTests(TestCase):
    """Escaneo en la puerta alrededor de la hora límite. Fiesta del viernes 11/12/2026 (abre sábado 01:00)."""

    def setUp(self):
        self.venue = make_venue("a")
        self.event = Event.objects.create(
            venue=self.venue, title="Fiesta", slug="fecha", starts_at=SATURDAY_01, is_published=True,
        )
        self.door = make_user("portero", self.venue, Membership.Role.DOOR)
        self.ticket = make_ticket(self.event)
        TicketType.objects.filter(pk=self.ticket.ticket_type_id).update(valid_until_time=time(2, 0))
        response = self.client.post(
            "/api/v1/door/login/", {"username": "portero", "password": PASSWORD}, content_type="application/json",
        )
        self.token = response.json()["token"]

    def scan(self, ticket, at):
        with mock.patch("catalog.door.timezone") as fake:
            fake.now.return_value = at
            return self.client.post(
                "/api/v1/door/venues/a/events/fecha/scan/", {"token": sign_ticket(ticket.id)},
                content_type="application/json", headers=auth(self.token),
            )

    def test_accepts_before_and_exactly_at_the_cutoff(self):
        response = self.scan(self.ticket, local(2026, 12, 12, 1, 59))
        self.assertEqual((response.status_code, response.json()["result"]), (200, "admitted"))
        other = make_ticket(self.event, buyer_name="Ana Gómez", type_name="Otra")
        TicketType.objects.filter(pk=other.ticket_type_id).update(valid_until_time=time(2, 0))
        response = self.scan(other, local(2026, 12, 12, 2, 0))  # justo a la hora: todavía vale
        self.assertEqual((response.status_code, response.json()["result"]), (200, "admitted"))

    def test_rejects_after_the_cutoff_and_does_not_burn_the_ticket(self):
        response = self.scan(self.ticket, local(2026, 12, 12, 2, 1))
        body = response.json()
        self.assertEqual(response.status_code, 409)
        self.assertEqual(body["result"], "ticket_expired")
        self.assertEqual(body["message"], "Entrada vencida: válida hasta las 02:00")
        self.assertEqual(body["ticket"]["holderName"], "Juan Pérez")
        self.assertEqual(body["ticket"]["validUntil"], "2026-12-12T02:00:00-03:00")
        self.assertIsNone(Ticket.objects.get(pk=self.ticket.pk).used_at)

    def test_a_late_scan_does_not_burn_and_an_earlier_one_still_works_if_the_limit_moves(self):
        self.assertEqual(self.scan(self.ticket, local(2026, 12, 12, 3)).status_code, 409)
        TicketType.objects.filter(pk=self.ticket.ticket_type_id).update(valid_until_time=time(4, 0))
        self.assertEqual(self.scan(self.ticket, local(2026, 12, 12, 3)).json()["result"], "admitted")

    def test_already_admitted_ticket_still_reports_already_used_after_the_cutoff(self):
        self.assertEqual(self.scan(self.ticket, local(2026, 12, 12, 1, 30)).json()["result"], "admitted")
        response = self.scan(self.ticket, local(2026, 12, 12, 5))
        self.assertEqual((response.status_code, response.json()["result"]), (409, "already_used"))

    def test_no_limit_works_at_any_time(self):
        TicketType.objects.filter(pk=self.ticket.ticket_type_id).update(valid_until_time=None)
        response = self.scan(self.ticket, local(2026, 12, 12, 9))
        self.assertEqual((response.status_code, response.json()["result"]), (200, "admitted"))

    def test_evening_cutoff_on_the_night_date_itself(self):
        # 23:30 es el viernes: a la 01:00 del sábado (cuando abre) ya venció.
        TicketType.objects.filter(pk=self.ticket.ticket_type_id).update(valid_until_time=time(23, 30))
        self.assertEqual(self.scan(self.ticket, local(2026, 12, 11, 23, 29)).json()["result"], "admitted")
        other = make_ticket(self.event, buyer_name="Ana Gómez", type_name="Otra")
        TicketType.objects.filter(pk=other.ticket_type_id).update(valid_until_time=time(23, 30))
        response = self.scan(other, local(2026, 12, 12, 1, 0))
        self.assertEqual((response.status_code, response.json()["result"]), (409, "ticket_expired"))
        self.assertEqual(response.json()["message"], "Entrada vencida: válida hasta las 23:30")

    def test_event_starting_at_23_has_the_same_night(self):
        Event.objects.filter(pk=self.event.pk).update(starts_at=FRIDAY_23)
        self.assertEqual(self.scan(self.ticket, local(2026, 12, 12, 1, 59)).json()["result"], "admitted")
        other = make_ticket(self.event, buyer_name="Ana Gómez", type_name="Otra")
        TicketType.objects.filter(pk=other.ticket_type_id).update(valid_until_time=time(2, 0))
        self.assertEqual(self.scan(other, local(2026, 12, 12, 2, 1)).json()["result"], "ticket_expired")

    def test_ticket_email_mentions_the_limit_with_the_resolved_day(self):
        from .ticket_email import build_message

        message = build_message(self.ticket.order)
        self.assertIn("hasta las 02:00", message.body)
        self.assertIn("sábado 12 de diciembre", message.body)  # no el viernes: cruza la medianoche


class BuyerNoticeTests(TestCase):
    """qrhora3: el comprador ve el horario límite en el pedido (antes de pagar) y en el mail, gratis o pago."""

    @classmethod
    def setUpTestData(cls):
        cls.venue = make_venue("a")
        cls.event = Event.objects.create(
            venue=cls.venue, title="Fiesta", slug="fecha", starts_at=SATURDAY_01 + timedelta(days=400), is_published=True,
        )
        cls.starts = cls.event.starts_at
        cls.free = TicketType.objects.create(
            event=cls.event, slug="free", name="Free", price=0, capacity=50, valid_until_time=time(2, 0),
        )
        cls.paid = TicketType.objects.create(
            event=cls.event, slug="general", name="General", price=5000, capacity=50, valid_until_time=time(3, 0),
        )
        cls.plain = TicketType.objects.create(event=cls.event, slug="plain", name="Sin limite", price=3000, capacity=50)

    def order(self, slug, key):
        return self.client.post(
            "/api/v1/venues/a/events/fecha/orders/",
            {"email": f"{key}@example.com", "name": "Ana Gómez", "items": [{"ticketTypeId": slug, "quantity": 1}]},
            content_type="application/json", headers={"Idempotency-Key": f"7d4e3d9e-2f07-4a1e-9a5f-0b3b3a6a9c{key[:2]}"},
        )

    def test_order_items_carry_the_resolved_limit_before_paying(self):
        from .night import resolve_valid_until

        pending = self.order("general", "11").json()["order"]
        self.assertEqual(pending["status"], "pending_payment")
        expected = resolve_valid_until(self.starts, time(3, 0)).isoformat()
        self.assertEqual(pending["items"][0]["validUntil"], expected)
        self.assertEqual(self.order("plain", "22").json()["order"]["items"][0]["validUntil"], None)

    def test_free_order_shows_the_limit_on_items_and_tickets(self):
        from .night import resolve_valid_until

        order = self.order("free", "33").json()["order"]
        expected = resolve_valid_until(self.starts, time(2, 0)).isoformat()
        self.assertEqual(order["status"], "paid")
        self.assertEqual(order["items"][0]["validUntil"], expected)
        self.assertEqual(order["tickets"][0]["validUntil"], expected)

    def mail_for(self, slug, key):
        from .models import Order
        from .ticket_email import build_message

        order_id = self.order(slug, key).json()["order"]["id"]
        order = Order.objects.get(pk=order_id)
        if order.paid_at is None:  # pago: lo emite la pasarela; acá lo emitimos igual que ella
            from .tickets import issue_tickets

            issue_tickets(order.pk)
            order.refresh_from_db()
        return build_message(order)

    def test_email_for_free_and_paid_has_a_highlighted_notice_with_the_day(self):
        for slug, key, hour in (("free", "44", "02:00"), ("general", "55", "03:00")):
            message = self.mail_for(slug, key)
            html = message.alternatives[0][0]
            for body in (message.body, html):
                self.assertIn(f"hasta las {hour} del", body)
                self.assertIn("Después de esa hora el QR no sirve en la puerta", body)
            self.assertIn("OJO CON EL HORARIO", message.body)
            self.assertIn("Ojo con el horario", html)

    def test_email_without_a_limit_has_no_notice(self):
        message = self.mail_for("plain", "66")
        self.assertNotIn("OJO CON EL HORARIO", message.body)
        self.assertNotIn("Ojo con el horario", message.alternatives[0][0])
        self.assertNotIn("Válida para ingresar", message.body)
