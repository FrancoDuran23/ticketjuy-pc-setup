"""Hora límite del QR de cada tanda ("Válida hasta"), resuelta contra la noche de la fecha.

Las fiestas cruzan la medianoche: si la fiesta es el viernes y el dueño pone 02:00, es el sábado a las 02:00.
Misma convención que la baja automática (catalog/cutoff.py) y que el panel (admin/_lib/dates.ts):
  - Una fecha que abre antes de las 08:00 (hora de Jujuy) es de la noche anterior.
  - La noche es el día calendario local de `starts_at`, menos un día si abre antes de las 08:00.
  - Una hora HH:MM antes de las 08:00 cae el día siguiente a la noche; de las 08:00 en adelante, el mismo día de la noche.
    noche vie, 23:30 -> vie 23:30     noche vie, 02:00 -> sáb 02:00     noche vie, 06:00 -> sáb 06:00
Jujuy está en UTC-3 todo el año (sin horario de verano): alcanza con un desfase fijo.
Lo que se guarda en la tanda es solo la hora (TicketType.valid_until_time): si la fecha se mueve, el límite la sigue.
"""
import re
from datetime import datetime, time, timedelta, timezone as dt_timezone

JUJUY = dt_timezone(timedelta(hours=-3))
NIGHT_EDGE_HOUR = 8

_HHMM = re.compile(r"^([01]\d|2[0-3]):([0-5]\d)$")


def parse_hhmm(value):
    """"02:00" -> time(2, 0). Cualquier otra cosa (incluso "2:00" o "02:00:00") -> None."""
    match = _HHMM.match(value) if isinstance(value, str) else None
    return time(int(match.group(1)), int(match.group(2))) if match else None


def night_date(starts_at):
    """Día calendario (hora de Jujuy) de la noche a la que pertenece la fecha."""
    local = starts_at.astimezone(JUJUY)
    return local.date() - timedelta(days=1 if local.hour < NIGHT_EDGE_HOUR else 0)


def resolve_valid_until(starts_at, valid_time):
    """Instante (aware) hasta el que vale el QR, o None si la tanda no tiene límite."""
    if valid_time is None:
        return None
    day = night_date(starts_at) + timedelta(days=1 if valid_time.hour < NIGHT_EDGE_HOUR else 0)
    return datetime(day.year, day.month, day.day, valid_time.hour, valid_time.minute, tzinfo=JUJUY)


def ticket_type_valid_until(ticket_type, starts_at):
    return resolve_valid_until(starts_at, ticket_type.valid_until_time)


def format_hhmm(valid_time):
    return valid_time.strftime("%H:%M") if valid_time else None
