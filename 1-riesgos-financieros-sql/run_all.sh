set -euo pipefail
cd "$(dirname "$0")"                       # rutas relativas: funciona desde cualquier carpeta

CLI=$(command -v mysql || command -v mariadb || { echo "No se encontró el cliente mysql/mariadb"; exit 1; })
ARGS=${MYSQL_ARGS:-}
OUT=resultados/salida_completa.txt
mkdir -p resultados
: > "$OUT"

correr () {   # $1 = archivo .sql ; $2 = "force" para tolerar errores esperados
  echo "=== $1 ===" | tee -a "$OUT"
  if [ "${2:-}" = "force" ]; then
    $CLI $ARGS -t --force --default-character-set=utf8mb4 < "sql/$1" 2>&1 | tee -a "$OUT" || true
  else
    $CLI $ARGS -t --default-character-set=utf8mb4 < "sql/$1" 2>&1 | tee -a "$OUT"
  fi
  echo | tee -a "$OUT"
}

correr 01_esquema.sql
correr 02_datos.sql
correr 03_vistas_indices.sql
correr 04_consultas_mercado.sql
correr 05_consultas_credito.sql
correr 06_procedimiento_transaccion.sql
correr 07_pruebas_integridad.sql force      # los 8 ERROR son esperados
correr 08_pruebas_transacciones.sql force   # modifica datos (COMMIT/ROLLBACK): va al final

echo "Listo. Salida completa en $OUT"
