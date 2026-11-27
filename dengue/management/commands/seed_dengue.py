"""Comando de gestión Django: `python manage.py seed_dengue --estrategia DNI`."""

from django.core.management.base import BaseCommand

import seed_dengue_nts211
from dengue import models as dengue_models


class Command(BaseCommand):
    help = (
        "Crea las tablas faltantes, carga toda la data fija de la NTS 211 y "
        "sincroniza las credenciales desde MAESTRO_PERSONAL y MAESTRO_ESTABLECIMIENTO."
    )

    def add_arguments(self, parser):
        parser.add_argument(
            "--estrategia",
            choices=["DNI", "COMPUESTO", "CODIGO_UNICO", "COLEGIATURA"],
            default="DNI",
            help="Estrategia para generar username (clave inicial = Codigo_Unico).",
        )
        parser.add_argument("--solo-esquema", action="store_true")
        parser.add_argument("--solo-seed", action="store_true")
        parser.add_argument("--solo-credenciales", action="store_true")

    def handle(self, *args, **options):
        if not options["solo_seed"] and not options["solo_credenciales"]:
            creadas = seed_dengue_nts211.crear_esquema_tablas(dengue_models)
            self.stdout.write(self.style.SUCCESS(f"Tablas creadas: {creadas or 'ninguna (ya existían)'}"))

        if not options["solo_esquema"] and not options["solo_credenciales"]:
            res = seed_dengue_nts211.cargar_data_fija(dengue_models)
            self.stdout.write(self.style.SUCCESS(f"Data fija cargada: {res}"))
            creado = seed_dengue_nts211.crear_cuenta_admin(dengue_models)
            self.stdout.write(self.style.SUCCESS(
                f"Usuario admin {'creado' if creado else 'actualizado'} (clave: {seed_dengue_nts211.ADMIN_SEED['password_prueba']})"
            ))

        if not options["solo_esquema"] and not options["solo_seed"]:
            creds = seed_dengue_nts211.sincronizar_credenciales_hisminsa(
                dengue_models,
                estrategia_usuario=options["estrategia"],
            )
            self.stdout.write(self.style.SUCCESS(f"Credenciales HISMINSA: {creds}"))
