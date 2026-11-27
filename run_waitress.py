import logging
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
    logging.getLogger("waitress").info("Servidor iniciando en 0.0.0.0:8090")
    serve(
        TransLogger(application, setup_console_handler=False),
        host="0.0.0.0",
        port=8090,
        # IIS (en la misma máquina) actúa como proxy inverso con HTTPS.
        # Se le indica a Waitress que confíe en el header X-Forwarded-Proto
        # que envía IIS, para que Django sepa que la petición llegó por HTTPS.
        trusted_proxy="127.0.0.1",
        trusted_proxy_headers="x-forwarded-proto",
    )
