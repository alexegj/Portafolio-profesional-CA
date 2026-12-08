# Modelo de scoring de crédito (probabilidad de incumplimiento) en R

[← Volver al portafolio](../README.md)

Construye y valida un **modelo de regresión logística** que estima la probabilidad de incumplimiento (**PD**) de solicitantes de crédito personal; lo convierte en un **puntaje (scorecard)**, en una **calificación** (AA a CCC) y en **pérdida esperada** (PD × LGD × EAD).

**Autor:** Alejandro Emiliano Gaytán Jaramillo · Actuaría y Ciencia de Datos, UMSNH
**Documento teórico:** [`docs/documento_teorico.md`](docs/documento_teorico.md)
**Relación con el [Proyecto 1 (SQL)](../1-riesgos-financieros-sql/):** en el Proyecto 1 la PD de cada calificación era un dato fijo de una tabla. Aquí esa PD se **estima con un modelo** y se comprueba si la misma tabla de calificaciones (AA, A, BBB, BB, B, CCC) coincide con el incumplimiento observado.

---

## Resumen ejecutivo

| Pregunta | Respuesta (datos simulados; 20,000 solicitudes; 30% para prueba) |
|---|---|
| ¿Qué tan bien ordena el modelo a buenos y malos pagadores? | **AUC = 0.694** en prueba (IC 95% bootstrap [0.671, 0.717]); Gini = 0.389; KS = 0.305 |
| ¿Es el mejor modelo posible? | Con estas variables, un modelo que conociera los parámetros verdaderos tendría AUC = 0.696: **el modelo está en el techo alcanzable** |
| ¿Mejora a una regla simple? | Sí: usar solo "atrasos previos" da AUC = 0.593 |
| ¿Las probabilidades están bien calibradas? | Sí: por deciles, la PD predicha y la tasa observada son cercanas (p. ej. decil 10: 22.9% predicho vs 22.2% observado) |
| ¿La escala de calificaciones del Proyecto 1 funciona? | La tasa observada sube de forma monótona: BBB 2.2% → BB 4.3% → B 8.7% → CCC 21.2% |
| ¿Se predice bien la pérdida de la cartera? | Pérdida esperada MXN 14.81 M vs. realizada MXN 14.51 M (razón 1.021) |
| ¿Se recuperan los parámetros con los que se generaron los datos? | Sí: los 10 parámetros verdaderos quedan dentro del IC 95% |

![Curva ROC](figures/01_curva_roc.png)

> **Los datos son simulados** con un modelo logístico conocido (con semilla fija). Esto permite **verificar** que el método funciona (recupera los parámetros). **No** son datos de ninguna institución. Para usar datos reales, ver [Datos reales](#datos-reales).

---

## Requisitos

| Necesitas | Versión probada | Notas |
|---|---|---|
| **R** | 4.3.3 (cualquier ≥ 4.0) | <https://cran.r-project.org> · Ubuntu: `sudo apt install r-base-core` |
| Paquetes de R | **ninguno** | solo R base (`stats`, `graphics`, `grDevices`, `utils`) |
| Gráficos | Cairo (viene con R en casi todos los sistemas) | si falta, usa el dispositivo por defecto |

## Cómo ejecutarlo (paso a paso)

1. Clona el repositorio y entra a la carpeta de este proyecto:
   ```bash
   git clone <URL-del-repositorio-portafolio-actuarial>
   cd portafolio-actuarial/3-scoring-credito-pd-r
   ```
2. Ejecuta todo (simula datos → modelo → pruebas):
   ```bash
   Rscript run_all.R
   ```
   Tarda menos de un minuto. Usa rutas relativas: funciona desde cualquier carpeta.
   *Con RStudio:* abre `run_all.R` y pulsa **Source**.
3. Revisa los resultados en:
   - `results/` (tablas CSV): `coeficientes_modelo.csv`, `metricas_prueba.csv`, `calibracion_deciles.csv`, `escala_calificaciones.csv`, `information_value.csv`, `perdida_esperada_vs_real.csv`, `confusion_prueba.csv`
   - `figures/` (4 gráficas) y la salida de referencia `results/salida_consola.txt`
4. El script termina con `Todas las pruebas pasaron.` (17 pruebas automáticas en `tests/pruebas.R`).

Los datos simulados son siempre los mismos (`set.seed(2026)`), así que tus resultados deben coincidir con `results/salida_consola.txt`.

## Datos reales

`R/02_modelo.R` espera un CSV en `data/solicitudes_credito_simulado.csv` con estas columnas (una fila por solicitud):

`id_solicitud, edad, ingreso_mensual, antiguedad_laboral, relacion_deuda_ingreso, atrasos_previos, utilizacion_tarjeta, vivienda_propia, plazo_meses, num_dependientes, monto_credito, incumplimiento` (1 = incumplió, 0 = pagó).

Para usar datos reales (por ejemplo *German Credit* del repositorio UCI o *Give Me Some Credit* de Kaggle): renombra y transforma tus columnas a ese formato, borra `data/parametros_verdaderos.csv` (solo existe con datos simulados) y ejecuta:

```bash
Rscript run_all.R --sin-simular
```

## Estructura

```
3-scoring-credito-pd-r/
├── README.md
├── run_all.R                                  ← ejecuta todo en orden
├── R/                                         ← PRODUCTO PRINCIPAL
│   ├── funciones_scoring.R                    ← AUC, Gini, KS, Brier, ROC, IV/WOE, scorecard, calificaciones
│   ├── 01_generar_datos.R                     ← simulación de solicitudes
│   └── 02_modelo.R                            ← modelo, validación, scorecard, pérdida esperada, figuras
├── tests/pruebas.R                            ← 17 pruebas automáticas
├── data/
│   ├── solicitudes_credito_simulado.csv       ← INSUMO (20,000 filas)
│   └── parametros_verdaderos.csv              ← solo para validar la simulación
├── results/                                   ← tablas CSV y salida de referencia
├── figures/                                   ← 4 figuras PNG
└── docs/documento_teorico.md                  ← porqué, para qué y cómo
```

## Flujo del análisis

1. **Partición** estratificada 70% entrenamiento / 30% prueba (el modelo nunca ve la prueba).
2. **Poder predictivo por variable:** Information Value (IV) con peso de la evidencia (WOE).
3. **Regresión logística** con 9 variables; odds ratios con IC 95%.
4. **Validación en prueba:** AUC (con IC bootstrap), Gini, KS, Brier, calibración por deciles, matriz de confusión con umbral de Youden y comparación contra un modelo de referencia.
5. **Scorecard:** PD → puntaje (600 puntos = odds 50:1; +20 puntos duplican las odds).
6. **Escala de calificaciones** AA–CCC (la misma del Proyecto 1) y **pérdida esperada** con LGD = 45%.

## Retos y cómo se resolvieron

| Reto | Solución |
|---|---|
| No tener datos reales de crédito reproducibles | Simulación con un proceso generador logístico **conocido**; además permite verificar el método (¿recupera los parámetros?) |
| Que el modelo no "memorice" | Partición entrenamiento/prueba y comparación AUC entrenamiento (0.714) vs. prueba (0.694): brecha pequeña |
| ¿Un AUC de 0.69 es bajo? | Se calculó el **techo teórico** con los parámetros verdaderos (0.696): el límite lo pone la información disponible, no el modelo |
| Primera versión con 6,000 filas estimaba mal una variable (la edad, a ~3 errores estándar de su valor verdadero) | Se comprobó con 200 réplicas que el estimador es insesgado (era variabilidad de muestreo) y se aumentó la muestra a 20,000 para mayor precisión |
| Ordenar poder predictivo sin sesgo por escala | Information Value con cuantiles y suavizado para evitar log(0) |
| Traducir una probabilidad a algo usable por negocio | Scorecard (PDO) y escala maestra de calificaciones por distancia logarítmica |
| Verificar que el código calcula bien | 17 pruebas: AUC contra conteo directo de pares, ROC contra AUC, propiedad de máxima verosimilitud, recuperación de parámetros |

## Limitaciones

- Datos simulados: las cifras demuestran el método, no sirven para decisiones reales.
- Sin validación **fuera de tiempo** (todas las solicitudes se mezclan) ni inferencia de rechazados.
- El efecto de cada variable es lineal en el logit y sin interacciones.
- LGD fija (45%) y EAD = monto del crédito.
- Variables como edad o vivienda pueden estar restringidas por normas contra la discriminación en créditos reales.
- Las calificaciones AA y A casi no tienen solicitudes (0 y 2), así que su tasa observada no es informativa.

## Referencias principales

Hosmer, Lemeshow y Sturdivant, *Applied Logistic Regression* · Siddiqi, *Intelligent Credit Scoring* · Hanley y McNeil (1982) · IASB, *IFRS 9* (2014) · Basel Committee, *Basilea II*.
