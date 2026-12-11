from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [("catalog", "0022_payment_ref_unico")]

    operations = [
        migrations.AddField(
            model_name="tickettype",
            name="valid_until_time",
            field=models.TimeField(
                blank=True, null=True,
                help_text="Hora (Jujuy) hasta la que vale el QR en la puerta. Antes de las 08:00 cuenta como el día después de la noche de la fecha (ver catalog/night.py). Vacío: sin límite.",
            ),
        ),
    ]
