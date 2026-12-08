# Sistema de Gestión de Riesgos Financieros en SQL

[← Volver al portafolio](../README.md)

Base de datos relacional (MariaDB / MySQL) que guarda y mide **riesgo de crédito** y **riesgo de mercado**: pérdida esperada, etapas de cartera tipo IFRS 9, volatilidad y Valor en Riesgo (VaR).

**Autor:** Alejandro Emiliano Gaytán Jaramillo · Licenciatura en Actuaría y Ciencia de Datos, UMSNH
**Origen:** proyecto **individual** de la materia *Administración y manejo de bases de datos*
**Documento teórico:** [`docs/documento_teorico.md`](docs/documento_teorico.md)

---

## Resumen ejecutivo

Un banco o una aseguradora solo puede medir bien sus riesgos si sus datos están ordenados y son confiables. Este proyecto diseña desde cero esa base de datos y responde con SQL preguntas como:

- ¿Cuánto dinero está en riesgo de no cobrarse y cuánto se espera perder? → **pérdida esperada = PD × LGD × EAD**
- ¿Qué créditos están en mora y en qué etapa de riesgo? → **etapas 1, 2 y 3 (estilo IFRS 9)**
- ¿Qué tan volátil es cada instrumento y cuánto podría perder un portafolio en un día? → **volatilidad y VaR 95%**
- ¿Algún portafolio está por rebasar su límite de inversión? → **transacción con ROLLBACK**

| Qué incluye | Detalle |
|---|---|
| Modelo | Diagrama entidad-relación, 8 tablas, normalizado hasta 3FN |
| Integridad | PRIMARY / FOREIGN KEY, UNIQUE, CHECK, NOT NULL, ENUM, ON DELETE CASCADE (+ 8 pruebas de datos inválidos) |
| Consultas | 15 consultas: JOIN, GROUP BY, HAVING, subconsultas, CTE, funciones de ventana (`LAG`, `ROW_NUMBER`, `SUM OVER`) |
| Vistas | 4 (`vw_posicion_valuada`, `vw_resumen_portafolio`, `vw_cartera`, `vw_perdida_esperada`) |
| Transacciones | Procedimiento `sp_registrar_posicion` con `START TRANSACTION`, `FOR UPDATE`, `SIGNAL`, manejador de errores y 6 pruebas |
| Optimización | 2 índices comprobados con `EXPLAIN` |

> **Los datos son simulados** (no pertenecen a ninguna institución). Los tickers son reales, los precios no. Fecha de corte del análisis: **30 de junio de 2025**.

![Diagrama entidad-relación](docs/img/diagrama_er.png)

---

## Requisitos

| Necesitas | Versión probada | Notas |
|---|---|---|
| Servidor **MariaDB** | 10.11 (cualquier 10.5+) | o **MySQL 8.0.16+** (antes, MySQL ignoraba los `CHECK`) |
| Cliente `mysql` o `mariadb` | el que trae el servidor | para la opción B |
| Bash | cualquiera | solo para `run_all.sh`; en Windows ver opción B-manual |

Funciones que se usan: funciones de ventana, CTE (`WITH`), `CHECK`, procedimientos almacenados. No hay dependencias de Python ni de otras librerías.

---

## Cómo ejecutarlo (paso a paso)

### Opción A — Google Colab (sin instalar nada)

1. Abre [`notebooks/riesgos_financieros_colab.ipynb`](notebooks/riesgos_financieros_colab.ipynb) en Colab (*Archivo → Subir cuaderno*), o usa la versión original: <https://colab.research.google.com/drive/1O8T9kT0R2BbtS_XVaa11GPkUo-fUCLWu>
2. **Entorno de ejecución → Ejecutar todo.**
3. El bloque 0 instala MariaDB (~1 minuto). Los bloques 1 a 7 crean la base, cargan datos y muestran los resultados.
4. Los mensajes `ERROR` del bloque 7 **son esperados**: son las pruebas de `ROLLBACK`.

### Opción B — Local, con un solo comando

```bash
git clone <URL-del-repositorio-portafolio-actuarial>
cd portafolio-actuarial/1-riesgos-financieros-sql
./run_all.sh
```

- Usa `root` sin contraseña por defecto. Si tu servidor pide contraseña o está en otro host:
  `MYSQL_ARGS="-u root -p -h 127.0.0.1" ./run_all.sh`
- Los scripts usan **rutas relativas**, así que se puede correr desde cualquier carpeta.
- Guarda toda la salida en `resultados/salida_completa.txt`.
- Es repetible: el script `01_esquema.sql` borra y recrea la base `riesgos_financieros`.

**Opción B-manual (Windows o sin Bash):** desde la carpeta del repositorio, ejecuta en orden:

```bash
mysql -u root -p -t < sql/01_esquema.sql
mysql -u root -p -t < sql/02_datos.sql
mysql -u root -p -t < sql/03_vistas_indices.sql
mysql -u root -p -t < sql/04_consultas_mercado.sql
mysql -u root -p -t < sql/05_consultas_credito.sql
mysql -u root -p -t < sql/06_procedimiento_transaccion.sql
mysql -u root -p -t --force < sql/07_pruebas_integridad.sql      # 8 errores esperados
mysql -u root -p -t --force < sql/08_pruebas_transacciones.sql   # modifica datos: va al final
```

### Opción C — Servidor con Docker

```bash
docker run --name mariadb-riesgos -e MARIADB_ALLOW_EMPTY_ROOT_PASSWORD=1 -p 3306:3306 -d mariadb:10.11
MYSQL_ARGS="-h 127.0.0.1 -P 3306 -u root" ./run_all.sh
```

### ¿Cómo sé que funcionó?

Compara tu salida con [`resultados/salida_completa.txt`](resultados/salida_completa.txt). Cifras clave:

| Métrica (al 30-jun-2025) | Resultado esperado |
|---|---|
| Créditos activos / cartera | 8 créditos / $3,768,146.69 |
| Pérdida esperada total | $374,069.59 (≈ 9.9% de la cartera) |
| Créditos en etapa 3 | 2 créditos, 15.8% de la cartera, **90%** de la pérdida esperada |
| Volatilidad anual más alta | CEMEXCPO, 56.24% |
| VaR 95% a 1 día, Renta Variable | $42,221.52 (4.36% de su valor) |
| `EXPLAIN` sin índice → con índice | 102 filas revisadas → 8 filas |
| `07_pruebas_integridad.sql` | exactamente 8 `ERROR` (todas las operaciones inválidas son rechazadas) |
| `08_pruebas_transacciones.sql` | 3 `ERROR - operación cancelada` y `total_posiciones = 7` |

---

## Estructura del repositorio

```
1-riesgos-financieros-sql/
├── README.md                          ← este archivo
├── run_all.sh                         ← ejecuta todo en orden
├── docs/
│   ├── documento_teorico.md           ← porqué, para qué y cómo (teoría y metodología)
│   └── img/diagrama_er.png
├── sql/                               ← PRODUCTO PRINCIPAL
│   ├── 01_esquema.sql                 ← base de datos y 8 tablas
│   ├── 02_datos.sql                   ← datos simulados
│   ├── 03_vistas_indices.sql          ← 4 vistas, 2 índices, EXPLAIN
│   ├── 04_consultas_mercado.sql       ← consultas 1 a 7
│   ├── 05_consultas_credito.sql       ← consultas 8 a 15
│   ├── 06_procedimiento_transaccion.sql
│   ├── 07_pruebas_integridad.sql      ← 8 intentos de meter datos inválidos
│   └── 08_pruebas_transacciones.sql   ← COMMIT y ROLLBACK
├── data/                              ← INSUMOS: las 8 tablas en .csv (para revisar en Excel/Python)
├── notebooks/riesgos_financieros_colab.ipynb
└── resultados/salida_completa.txt     ← salida de referencia
```

`data/*.csv` son una copia de lectura de lo que carga `sql/02_datos.sql`; la base se construye siempre desde los `.sql`.

---

## Retos y cómo se resolvieron

| Reto | Solución |
|---|---|
| Saldo, días de atraso, etapa y valor de mercado se pueden calcular: guardarlos crea redundancia y se desactualizan | No se guardan; se calculan en **vistas** a partir de las cuotas y precios (3FN) |
| Mantener la fecha de corte en un solo lugar | Está escrita solo en las vistas, y los resultados son reproducibles |
| Dos compras simultáneas podían rebasar el límite del portafolio | `SELECT … FOR UPDATE` bloquea el portafolio dentro de la transacción |
| Evitar datos absurdos sin depender del programa que use la base | Restricciones `CHECK`, `FOREIGN KEY`, `UNIQUE`; probadas con 8 inserciones inválidas |
| ¿El índice realmente ayuda? | `EXPLAIN` con `IGNORE INDEX`: baja de 102 a 8 filas. En la consulta 10 el optimizador **no** lo usa (69 de 102 cuotas ya vencieron): un índice solo ayuda con filtros selectivos |
| Particionar `precio_diario` | Descartado: MySQL no permite llaves foráneas en tablas particionadas y son solo 84 filas. Se documenta cómo hacerlo si crece |
| El error de un `CHECK` cambia según el motor (4025 en MariaDB, 3819 en MySQL 8) | Se documenta; el comportamiento es el mismo: se rechaza la fila |

## Limitaciones

- Datos simulados: los resultados demuestran el sistema, no sirven para decisiones reales.
- El VaR de un portafolio es la **suma** de los VaR de sus posiciones (supone correlación = 1), por lo que sobreestima el riesgo.
- La volatilidad se estima con solo 20 rendimientos diarios.
- No se modelan intereses moratorios, garantías ni pagos parciales; la LGD es un dato fijo por crédito.

Detalle y justificación en el [documento teórico](docs/documento_teorico.md).

## Referencias principales

Codd (1970) · Hull, *Risk Management and Financial Institutions* · IASB, *IFRS 9* (2014) · J.P. Morgan/Reuters, *RiskMetrics Technical Document* (1996) · Manual de MySQL 8.0 / MariaDB.
