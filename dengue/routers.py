# Tablas maestras que viven en SQL Server (BDHIS_MINSA) — solo lectura.
_HISMINSA_TABLES = {
    "MAESTRO_HIS_ESTABLECIMIENTO",
    "MAESTRO_PERSONAL",
    "MAESTRO_PACIENTE",
}


def _es_maestro(model):
    return getattr(model._meta, "db_table", None) in _HISMINSA_TABLES


class HisMinsaRouter:
    """
    Enruta las tres tablas maestras de HISMINSA al alias 'hisminsa' (SQL Server)
    y el resto al alias 'default' (SQLite).  Bloquea escrituras y migraciones
    contra el servidor SQL Server.
    """

    def db_for_read(self, model, **hints):
        if _es_maestro(model):
            return "hisminsa"
        return None

    def db_for_write(self, model, **hints):
        # Las tablas maestras son de solo lectura desde esta app.
        if _es_maestro(model):
            raise RuntimeError(
                f"La tabla {model._meta.db_table} es de solo lectura en esta aplicación."
            )
        return None

    def allow_relation(self, obj1, obj2, **hints):
        # Permitir relaciones aunque los objetos estén en bases distintas
        # (las FK a maestros usan db_constraint=False).
        return True

    def allow_migrate(self, db, app_label, model_name=None, **hints):
        # Nunca migrar hacia el SQL Server.
        if db == "hisminsa":
            return False
        # Las tablas maestras no se crean ni modifican desde Django.
        if model_name in {"maestroestablecimiento", "maestropersonal", "maestropaciente"}:
            return False
        return None
