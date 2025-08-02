#!/bin/bash

# Detener el script si un comando falla
set -e

# --- CONFIGURACIÓN ---
# Reemplaza con tus propios valores
EC2_HOST="ec2-xx-xx-xx-xx.compute-1.amazonaws.com" # La IP pública o DNS de tu EC2
EC2_USER="ubuntu"                                 # Usualmente 'ubuntu' para instancias Ubuntu
EC2_KEY_PATH="~/.ssh/tu-llave.pem"                 # La ruta a tu llave .pem para conectar a EC2

# --- Nombres y Rutas ---
BINARY_NAME="medico-back"
LOCAL_ENV_FILE="production.env"
REMOTE_APP_DIR="/home/ubuntu/app"

# --- INICIO DEL SCRIPT ---

echo ">>> 1. Compilando el binario para Linux..."
# GOOS=linux y GOARCH=amd64 aseguran que el binario funcione en la mayoría de las instancias EC2.
GOOS=linux GOARCH=amd64 go build -o $BINARY_NAME .

echo ">>> 2. Transfiriendo archivos al servidor EC2..."
# Copia el binario compilado
scp -i $EC2_KEY_PATH ./$BINARY_NAME $EC2_USER@$EC2_HOST:$REMOTE_APP_DIR/

# Copia el archivo de entorno y lo renombra a .env en el servidor
scp -i $EC2_KEY_PATH ./$LOCAL_ENV_FILE $EC2_USER@$EC2_HOST:$REMOTE_APP_DIR/.env

echo ">>> 3. Desplegando la nueva versión en el servidor..."
# Ejecuta comandos remotamente vía SSH
ssh -i $EC2_KEY_PATH $EC2_USER@$EC2_HOST << 'EOF'
  # Detiene el proceso anterior si está corriendo
  # 'pkill' buscará un proceso por su nombre y lo detendrá.
  # El '|| true' es para que no falle el script si el proceso no existe (primer despliegue).
  pkill medico-back || true

  # Navega al directorio de la aplicación
  cd /home/ubuntu/app

  # Inicia el nuevo binario en segundo plano
  # 'nohup' asegura que el proceso siga corriendo aunque cerremos la sesión SSH.
  # '>/dev/null 2>&1' redirige toda la salida a la nada para que no se llene el disco.
  # Para depurar, puedes cambiarlo a '> app.log 2>&1' para guardar los logs en un archivo.
  nohup ./medico-back > app.log 2>&1 &

  echo "✅ ¡Despliegue completado!"
EOF

echo ">>> Limpiando binario local..."
rm $BINARY_NAME

ssh -i $EC2_KEY_PATH $EC2_USER@$EC2_HOST << 'EOF'
  sudo systemctl daemon-reload
  sudo systemctl enable medico-back
  sudo systemctl restart medico-back
  echo "✅ ¡Servicio desplegado con systemd!"
EOF