import django.db.models.deletion
import django.utils.timezone
from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ("dengue", "0003_demo_sqlite_revert"),
    ]

    operations = [
        migrations.CreateModel(
            name="VademecumMedicamento",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("nombre", models.CharField(max_length=150, verbose_name="Nombre comercial / genérico")),
                ("principio_activo", models.CharField(max_length=150, verbose_name="Principio activo")),
                (
                    "origen",
                    models.CharField(
                        choices=[("NTS", "Norma NTS 211 (referencia)"), ("CUSTOM", "Personalizado / Establecimiento")],
                        default="CUSTOM",
                        max_length=10,
                        verbose_name="Origen del registro",
                    ),
                ),
                (
                    "tipo_uso",
                    models.CharField(
                        choices=[
                            ("INDICADO", "Indicado / Recomendado"),
                            ("CONTRAINDICADO", "Contraindicado / Evitar"),
                            ("PRECAUCION", "Usar con precaución"),
                        ],
                        default="INDICADO",
                        max_length=20,
                        verbose_name="Tipo de uso",
                    ),
                ),
                (
                    "via",
                    models.CharField(
                        choices=[
                            ("ORAL", "Vía Oral"),
                            ("IV", "Intravenosa (EV)"),
                            ("IM", "Intramuscular"),
                            ("SL", "Sublingual"),
                            ("TOPICA", "Tópica"),
                            ("MULTIPLE", "Múltiples vías"),
                        ],
                        default="ORAL",
                        max_length=10,
                        verbose_name="Vía de administración",
                    ),
                ),
                (
                    "indicacion",
                    models.TextField(
                        help_text="Descripción del uso clínico, cuándo y por qué se usa.",
                        verbose_name="Indicación clínica",
                    ),
                ),
                (
                    "dosis_descripcion",
                    models.TextField(
                        blank=True,
                        default="",
                        help_text="Dosis, frecuencia y duración según NTS u otros criterios.",
                        verbose_name="Descripción de dosis",
                    ),
                ),
                (
                    "contraindicaciones_texto",
                    models.TextField(blank=True, default="", verbose_name="Contraindicaciones y advertencias"),
                ),
                (
                    "precauciones_texto",
                    models.TextField(blank=True, default="", verbose_name="Precauciones de uso"),
                ),
                ("activo", models.BooleanField(default=True, verbose_name="Activo en el Vademécum")),
                ("orden", models.PositiveSmallIntegerField(default=0, verbose_name="Orden de presentación")),
                (
                    "creado_en",
                    models.DateTimeField(default=django.utils.timezone.now, verbose_name="Fecha de creación"),
                ),
                ("modificado_en", models.DateTimeField(auto_now=True, verbose_name="Última modificación")),
                (
                    "modificado_por",
                    models.CharField(blank=True, default="", max_length=50, verbose_name="Modificado por (username)"),
                ),
                (
                    "fase",
                    models.ForeignKey(
                        blank=True,
                        help_text="Dejar vacío si aplica a todas las fases.",
                        null=True,
                        on_delete=django.db.models.deletion.PROTECT,
                        related_name="vademecum_medicamentos",
                        to="dengue.faseenfermedad",
                        verbose_name="Fase del dengue (null = todas)",
                    ),
                ),
                (
                    "grupo",
                    models.ForeignKey(
                        blank=True,
                        help_text="Dejar vacío si aplica a todos los grupos de clasificación.",
                        null=True,
                        on_delete=django.db.models.deletion.PROTECT,
                        related_name="vademecum_medicamentos",
                        to="dengue.grupoclasificacion",
                        verbose_name="Grupo clínico (null = todos los grupos)",
                    ),
                ),
                (
                    "poblacion",
                    models.ForeignKey(
                        blank=True,
                        help_text="Dejar vacío si aplica a todas las poblaciones.",
                        null=True,
                        on_delete=django.db.models.deletion.PROTECT,
                        related_name="vademecum_medicamentos",
                        to="dengue.categoriapoblacion",
                        verbose_name="Población (null = todas)",
                    ),
                ),
            ],
            options={
                "verbose_name": "Medicamento del Vademécum",
                "verbose_name_plural": "Vademécum del Dengue",
                "db_table": "DENGUE_VADEMECUM_MEDICAMENTO",
                "ordering": ["orden", "tipo_uso", "nombre"],
            },
        ),
        migrations.AddIndex(
            model_name="vademecummedicamento",
            index=models.Index(fields=["origen", "activo"], name="idx_vadem_origen_activo"),
        ),
        migrations.AddIndex(
            model_name="vademecummedicamento",
            index=models.Index(fields=["tipo_uso", "activo"], name="idx_vadem_tipo_activo"),
        ),
    ]
