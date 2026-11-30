import os
from django.contrib.auth import get_user_model
from catalog.models import Venue, Membership
U = get_user_model()
def mk(name, pwd, su=False):
    u, _ = U.objects.get_or_create(username=name)
    u.set_password(pwd); u.is_superuser = su; u.is_staff = su; u.is_active = True; u.save()
    return u
mk("admin", os.environ["P_ADMIN"], su=True)
v = Venue.objects.get(slug="infinity")
for name, env, role in [("infinity-admin", "P_VADMIN", "admin"), ("infinity-puerta", "P_DOOR", "door")]:
    Membership.objects.update_or_create(venue=v, user=mk(name, os.environ[env]), defaults={"role": role})
print("USERS_OK")
