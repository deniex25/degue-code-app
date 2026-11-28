import logging
import os
from waitress import serve
from paste.translogger import TransLogger
from config.wsgi import application

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
    handlers=[
        logging.FileHandler("servidor.log", encoding="utf-8"),
        logging.StreamHandler(),
    ],
)

if __name__ == "__main__":
    # En IIS usar WAITRESS_HOST=127.0.0.1 para que el puerto solo sea
    # accesible desde el propio servidor (a través del proxy de IIS).
    # En Docker se deja 0.0.0.0.
    host = os.environ.get("WAITRESS_HOST", "0.0.0.0")
    port = int(os.environ.get("WAITRESS_PORT", "8090"))
    logging.getLogger("waitress").info("Servidor iniciando en %s:%s", host, port)
    serve(
        TransLogger(application, setup_console_handler=False),
        host=host,
        port=port,
        # IIS (en la misma máquina) actúa como proxy inverso con HTTPS.
        # Se le indica a Waitress que confíe en el header X-Forwarded-Proto
        # que envía IIS, para que Django sepa que la petición llegó por HTTPS.
        trusted_proxy="127.0.0.1",
        trusted_proxy_headers="x-forwarded-proto",
    )
