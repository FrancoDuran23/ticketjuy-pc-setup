"""Baja automática de las fechas: pasada su hora de baja ya no se aceptan pedidos nuevos.

Misma regla que el front (src/lib/cutoff.ts): la fecha se da de baja a las 10:00 (hora de Jujuy) del primer
día calendario DESPUÉS de su noche. Una fecha que abre antes de las 08:00 es de la noche anterior.
  abre sáb 01:00 -> noche del viernes -> baja sáb 10:00
  abre vie 22:00 -> noche del viernes -> baja sáb 10:00
Argentina no tiene horario de verano y Jujuy está en UTC-3 todo el año, así que alcanza con un desfase fijo
(sin depender de la base de zonas horarias del sistema).
"""
from datetime import datetime, timedelta, timezone as dt_timezone

from django.utils import timezone

JUJUY = dt_timezone(timedelta(hours=-3))
CUTOFF_HOUR = 10
NIGHT_EDGE_HOUR = 8


def event_cutoff(starts_at):
    """Instante (aware) en que la fecha sale de la venta."""
    local = starts_at.astimezone(JUJUY)
    day = local.date() + timedelta(days=0 if local.hour < NIGHT_EDGE_HOUR else 1)
    return datetime(day.year, day.month, day.day, CUTOFF_HOUR, tzinfo=JUJUY)


def event_finished(event, now=None):
    return (now or timezone.now()) >= event_cutoff(event.starts_at)
