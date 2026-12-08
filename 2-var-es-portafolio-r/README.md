# VaR y Expected Shortfall de un portafolio en R, con backtesting

[← Volver al portafolio](../README.md)

Mide el riesgo de mercado de un portafolio de 4 instrumentos con **cuatro métodos** (suma de VaR, normal con covarianzas, simulación histórica y Monte Carlo), calcula el **Expected Shortfall (ES)** y **valida** los modelos con backtesting (pruebas de Kupiec y Christoffersen, semáforo de Basilea).

**Autor:** Alejandro Emiliano Gaytán Jaramillo · Actuaría y Ciencia de Datos, UMSNH
**Documento teórico:** [`docs/documento_teorico.md`](docs/documento_teorico.md)
**Relación con el [Proyecto 1 (SQL)](../1-riesgos-financieros-sql/):** usa el mismo portafolio (mismos valores de mercado al 30-jun-2025) y resuelve la limitación que ahí quedó pendiente: el VaR del portafolio como **suma** de VaR individuales (correlación = 1) sobreestima el riesgo; aquí se calcula con la matriz de covarianzas y se mide cuánto.

---

## Resumen ejecutivo

| Pregunta | Respuesta (datos simulados, 1 día, portafolio de MXN 3,335,311.10) |
|---|---|
| ¿Cuánto sobreestima la suma de VaR individuales? | **+63.9%** frente al VaR con covarianzas (95%): MXN 56,506 vs 34,485 |
| ¿El supuesto normal subestima las pérdidas extremas? | Al 99%, el VaR normal y el histórico casi coinciden (MXN 48,772 vs 48,872), pero el **ES normal (55,876) queda 17.7% por debajo del ES histórico (67,859)**: el VaR no ve la cola, el ES sí |
| ¿Los modelos pasan el backtesting? | Kupiec no rechaza ninguno (792 días). EWMA al 99% muestra agrupamiento de excepciones (Christoffersen p = 0.015). Semáforo de Basilea (últimos 250 d, 99%): histórico **verde**, normal y EWMA **amarillo** |

![Backtesting](figures/03_backtesting_99.png)

> **Los datos son simulados** (colas gruesas, correlaciones y volatilidad que se agrupa, con semilla fija): así se sabe cómo son los datos y se puede juzgar a los métodos. Para usar precios reales, ver la sección [Datos reales](#datos-reales).

---

## Requisitos

| Necesitas | Versión probada | Notas |
|---|---|---|
| **R** | 4.3.3 (cualquier ≥ 4.0) | <https://cran.r-project.org> · Ubuntu: `sudo apt install r-base-core` |
| Paquetes de R | **ninguno** | solo R base: `stats`, `graphics`, `grDevices`, `utils` |
| Gráficos | Cairo (viene con R en casi todos los sistemas) | si falta, el script usa el dispositivo por defecto |

No hay que instalar librerías.

## Cómo ejecutarlo (paso a paso)

1. Descarga o clona el repositorio:
   ```bash
   git clone <URL-del-repositorio-portafolio-actuarial>
   cd portafolio-actuarial/2-var-es-portafolio-r
   ```
2. Ejecuta todo (simula datos → análisis → pruebas):
   ```bash
   Rscript run_all.R
   ```
   Tarda menos de un minuto. Funciona desde cualquier carpeta (usa rutas relativas).
   *Con RStudio:* abre `run_all.R` y pulsa **Source**.
3. Revisa los resultados:
   - Tablas: `results/var_es_estatico.csv` y `results/backtesting.csv`
   - Figuras: carpeta `figures/`
   - Salida de referencia de la consola: `results/salida_consola.txt`
4. El script termina con `Todas las pruebas pasaron.` (11 pruebas automáticas en `tests/pruebas.R`).

Los datos simulados son siempre los mismos (`set.seed(2025)`): tus resultados deben coincidir con `results/salida_consola.txt`.

## Datos reales

El archivo de entrada es `data/precios_simulados.csv` con columnas `fecha, WALMEX, CEMEXCPO, MBONO34, USDMXN` (precios de cierre diarios, fechas ascendentes). Para usar precios reales:

1. Descarga las series (por ejemplo, de Yahoo Finance: `WALMEX.MX`, `CEMEXCPO.MX`; de Banxico SIE: tipo de cambio FIX; el bono M, de tu proveedor de precios).
2. Guárdalas con ese mismo formato en `data/precios_simulados.csv`.
3. Ajusta los valores de mercado del portafolio en `R/02_analisis.R` (vector `valores`).
4. Ejecuta sin volver a simular: `Rscript run_all.R --sin-simular`

---

## Estructura

```
2-var-es-portafolio-r/
├── README.md
├── run_all.R                    ← ejecuta todo en orden
├── R/                           ← PRODUCTO PRINCIPAL
│   ├── funciones_riesgo.R       ← VaR (4 métodos), ES, Kupiec, Christoffersen, Basilea
│   ├── 01_generar_datos.R       ← simulación de precios
│   └── 02_analisis.R            ← VaR/ES, backtesting y figuras
├── tests/pruebas.R              ← 11 pruebas automáticas
├── data/precios_simulados.csv   ← INSUMO (1,043 días × 4 instrumentos)
├── results/                     ← tablas CSV y salida de referencia
├── figures/                     ← 4 figuras PNG
└── docs/documento_teorico.md    ← porqué, para qué y cómo
```

## Qué hace cada método

| Método | Idea | Ventaja | Límite |
|---|---|---|---|
| Suma de VaR individuales | VaR de cada activo, sumado (correlación = 1) | Simple; el del Proyecto 1 | Ignora diversificación: sobreestima |
| Normal con covarianzas | $V\,z_\alpha\sqrt{w^\top\Sigma w}$ | Usa correlaciones; fórmula cerrada | Supone normalidad: colas delgadas |
| Simulación histórica | Cuantil de las pérdidas pasadas | Sin supuesto de distribución | Depende de la ventana; pocas observaciones en la cola |
| Monte Carlo | Simula rendimientos normales correlacionados (Cholesky) | Flexible para extender | Con normal, converge al método paramétrico |
| EWMA (solo backtesting) | Volatilidad con pesos exponenciales (λ = 0.94) | Reacciona rápido a cambios de volatilidad | Supone normalidad |

## Retos y cómo se resolvieron

| Reto | Solución |
|---|---|
| No tener precios reales accesibles de forma reproducible | Simulador con colas gruesas (t de Student, 5 g.l.), correlaciones y volatilidad que se agrupa; semilla fija; y modo `--sin-simular` para datos reales |
| Que la matriz de correlaciones simulada fuera válida | Se verifica que sea definida positiva (`stopifnot` con eigenvalores) antes de usar Cholesky |
| Logaritmo de 0 en las pruebas de verosimilitud (0 excepciones) | Función `xlogy` con la convención 0·log 0 = 0 |
| ¿Cómo saber si el código calcula bien? | 11 pruebas automáticas: casos con respuesta conocida (Kupiec con tasa exacta da LR = 0), propiedades teóricas (ES ≥ VaR, diversificación, Monte Carlo ≈ paramétrico) |
| Evitar mirar el futuro en el backtesting | Para el día *t* se estima solo con los 250 días anteriores (`t-250 … t-1`) |
| Interpretar bien varias pruebas a la vez | Con 12 pruebas al 5%, un rechazo aislado es esperable por azar; se discute en el documento teórico |

## Limitaciones

- Datos simulados: los resultados evalúan **métodos**, no recomiendan decisiones reales.
- Pesos constantes y horizonte de 1 día (escalar por √h solo es válido bajo supuestos fuertes).
- El Monte Carlo es normal; no incorpora colas gruesas ni cambios de volatilidad.
- En la muestra hay una sola ganancia extrema (+4.7 %, jun-2023) que alarga la cola de ganancias: es azar de la simulación.

## Referencias principales

Jorion, *Value at Risk* · J.P. Morgan/Reuters, *RiskMetrics Technical Document* (1996) · Kupiec (1995) · Christoffersen (1998) · Acerbi y Tasche (2002) · Basel Committee (1996).
