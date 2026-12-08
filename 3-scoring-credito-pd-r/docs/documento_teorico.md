# Documento teórico y metodológico
## Scoring de crédito: modelo de probabilidad de incumplimiento (PD) en R

**Autor:** Alejandro Emiliano Gaytán Jaramillo · Actuaría y Ciencia de Datos, UMSNH

---

## Resumen

El proyecto estima la probabilidad de que un solicitante de crédito incumpla, la valida con métricas estándar de la industria y la convierte en puntaje, calificación y pérdida esperada.

1. **¿Por qué?** Porque otorgar crédito exige distinguir a quien probablemente pagará de quien no, y porque el parámetro **PD** es la pieza que alimenta la pérdida esperada, las reservas y el capital (sección 1).
2. **¿Para qué?** Para tener un modelo transparente, validado y utilizable (decisión, precio, reservas) y enlazarlo con la pérdida esperada del Proyecto 1 (sección 2).
3. **¿Cómo?** Con regresión logística, Information Value, métricas de discriminación y calibración, y un escalamiento a puntaje (secciones 3 y 4).

---

## 1. El porqué

### 1.1 Contexto

Un banco o una financiera que presta dinero enfrenta **riesgo de crédito**: que el cliente no pague. Para controlarlo necesita estimar, antes de prestar, la probabilidad de incumplimiento. Esa probabilidad se usa para:

- **Aprobar o rechazar** una solicitud y fijar su tasa (a mayor riesgo, mayor tasa).
- **Calcular la pérdida esperada** $EL=PD\times LGD\times EAD$ y con ella las **reservas** (IFRS 9 exige pérdidas crediticias esperadas) y el **capital** (Basilea; los bancos con modelos internos estiman la PD de su cartera).
- **Monitorear** la cartera por calificación (como en el Proyecto 1).

### 1.2 Problemática

1. **Selección adversa:** quienes más necesitan un crédito suelen ser los más riesgosos; decidir "a ojo" lleva a pérdidas.
2. **Subjetividad:** sin un modelo, dos analistas deciden distinto el mismo caso.
3. **Un modelo mal validado es peor que ninguno:** puede ordenar bien (distinguir buenos y malos) y aun así dar probabilidades incorrectas (mala calibración), o funcionar solo con los datos con que se entrenó (sobreajuste).

**Problema que resuelve el proyecto:** construir un modelo de PD interpretable y **demostrar con evidencia** que (a) ordena bien el riesgo, (b) sus probabilidades son confiables y (c) sirve para estimar la pérdida de la cartera.

## 2. El para qué

### 2.1 Objetivo general
Estimar y validar la probabilidad de incumplimiento de solicitantes de crédito personal con regresión logística, y traducirla a puntaje, calificación y pérdida esperada.

### 2.2 Objetivos específicos
1. Medir el poder predictivo de cada variable (Information Value).
2. Ajustar un modelo logístico e interpretar sus coeficientes como razones de momios (odds ratios).
3. Evaluar discriminación (AUC, Gini, KS) y calibración fuera de la muestra de entrenamiento.
4. Construir un scorecard con la convención estándar (base 600, PDO 20).
5. Asignar calificaciones con la tabla de PD del Proyecto 1 y comparar la pérdida esperada con la realizada.
6. Verificar con pruebas automáticas que el código y el método son correctos.

### 2.3 Impacto
Un analista de riesgos puede decidir con criterios explícitos y medibles, justificar cada variable ante un regulador o auditor, y estimar cuánto reservar.

---

## 3. Fundamento teórico

### 3.1 Regresión logística

Sea $y_i\in\{0,1\}$ (1 = incumplió) y $x_i$ el vector de variables. El modelo supone

$$P(y_i=1\mid x_i)=p_i=\frac{1}{1+e^{-\eta_i}},\qquad \eta_i=\beta_0+\beta_1x_{i1}+\dots+\beta_kx_{ik}\quad\Longleftrightarrow\quad \ln\frac{p_i}{1-p_i}=\eta_i$$

Es decir, el **logit** (logaritmo de los momios) es lineal en las variables. Se eligió porque (i) $p_i$ siempre queda en $(0,1)$, (ii) los coeficientes se interpretan directamente y (iii) es el estándar en scoring, lo que facilita auditarlo.

**Estimación por máxima verosimilitud.** Se maximiza

$$\ell(\beta)=\sum_{i}\big[\,y_i\ln p_i+(1-y_i)\ln(1-p_i)\,\big]$$

No tiene solución cerrada; R (`glm`) la obtiene por mínimos cuadrados iterativamente reponderados (equivalente a Newton–Raphson). Las ecuaciones de verosimilitud son $\sum_i (y_i-p_i)\,x_{ij}=0$; como hay intercepto, **$\sum_i p_i=\sum_i y_i$**: la PD media ajustada coincide exactamente con la tasa de incumplimiento de entrenamiento (propiedad que se verifica en las pruebas).

**Interpretación.** Al aumentar $x_j$ en una unidad, los momios $p/(1-p)$ se multiplican por $e^{\beta_j}$ (**odds ratio**). Por ejemplo, un OR de 1.76 para "atrasos previos" significa que cada atraso previo multiplica los momios de incumplir por 1.76.

**Inferencia.** Para cada coeficiente: error estándar de la matriz de información, estadístico de Wald $z=\hat\beta_j/\text{EE}(\hat\beta_j)$ y **IC 95%** $\hat\beta_j\pm1.96\,\text{EE}$ (el IC del OR se obtiene con $e^{(\cdot)}$). Para comparar modelos: **desvianza** $-2\ell$ y **AIC** $=-2\ell+2(k+1)$.

### 3.2 Poder predictivo univariado: WOE e IV

Se agrupa una variable en intervalos (cuantiles). Con $B_k$ y $G_k$ los malos y buenos del grupo $k$, y $B,G$ los totales:

$$WOE_k=\ln\frac{G_k/G}{B_k/B},\qquad IV=\sum_k\Big(\frac{G_k}{G}-\frac{B_k}{B}\Big)\,WOE_k$$

Regla práctica (Siddiqi): $IV<0.02$ inútil; $0.02$–$0.1$ débil; $0.1$–$0.3$ media; $0.3$–$0.5$ fuerte; $>0.5$ sospechosa (posible fuga de información). El IV es un filtro previo; el modelo final considera las variables en conjunto.

### 3.3 Evaluación del modelo

**Discriminación** (¿ordena bien?):

- **AUC:** probabilidad de que un malo elegido al azar tenga mayor PD que un bueno elegido al azar. Equivale al estadístico de Mann–Whitney: $AUC=\frac{1}{n_1 n_0}\sum_{i:y_i=1}\sum_{j:y_j=0}\big[\mathbf 1(p_i>p_j)+\tfrac12\mathbf 1(p_i=p_j)\big]$. Vale 0.5 al azar y 1 en separación perfecta.
- **Gini** $=2\,AUC-1$.
- **KS:** máxima distancia entre las distribuciones acumuladas del puntaje de malos y buenos.
- **IC del AUC** por *bootstrap* (500 remuestreos de la muestra de prueba).

**Calibración** (¿las probabilidades son correctas?):

- **Puntaje de Brier:** $\frac1n\sum(p_i-y_i)^2$.
- **Tabla por deciles:** se ordenan las solicitudes por PD predicha, se forman 10 grupos y se compara la PD media con la tasa observada. Un modelo puede tener buen AUC y mala calibración (y viceversa), por eso se revisan ambos.

**Umbral de decisión.** Se usa el **índice de Youden** $J=\text{sensibilidad}+\text{especificidad}-1$ elegido **en entrenamiento**. Con una tasa base de 8%, la **precisión** (proporción de rechazados que realmente incumplirían) es baja aunque el modelo sea bueno; el umbral óptimo en la práctica depende del costo de cada tipo de error.

**Fuera de muestra.** Todas las métricas se reportan en la muestra de prueba; además se compara el AUC de entrenamiento con el de prueba para detectar sobreajuste.

### 3.4 Scorecard

Se transforma la PD en puntos con la convención de la industria:

$$\text{Puntaje}=\text{Offset}+\text{Factor}\cdot\ln\!\frac{1-PD}{PD},\qquad \text{Factor}=\frac{PDO}{\ln 2},\quad \text{Offset}=P_0-\text{Factor}\cdot\ln(\text{odds}_0)$$

Con $P_0=600$ puntos para momios buenos:malos de 50:1 y $PDO=20$: **cada 20 puntos duplican los momios**. Resulta Factor $=28.854$ y Offset $=487.123$. Un puntaje de 600 corresponde a PD = 1/51 ≈ 1.96%.

### 3.5 Escala de calificaciones y pérdida esperada

La tabla del Proyecto 1 asigna PD: AA 0.1%, A 0.3%, BBB 1%, BB 3.5%, B 9%, CCC 25%. Cada PD estimada se asigna a la calificación más cercana **en escala logarítmica**, con cortes en las medias geométricas $\sqrt{PD_j\,PD_{j+1}}$ (0.17%, 0.55%, 1.9%, 5.6%, 15%). La pérdida esperada de cada crédito es

$$EL_i=PD_i\times LGD\times EAD_i$$

con LGD = 45% y EAD = monto del crédito. Se compara la suma de $EL_i$ con la pérdida **realizada** $\sum_i y_i\,LGD\,EAD_i$ en la muestra de prueba (una especie de backtesting de la pérdida).

---

## 4. Metodología paso a paso

| # | Paso | Detalle | Archivo |
|---|---|---|---|
| 1 | Generar datos | 20,000 solicitudes; 9 variables; incumplimiento con un modelo logístico **conocido**, intercepto calibrado para una tasa de 8%. La variable `num_dependientes` no tiene efecto real (control) | `R/01_generar_datos.R` |
| 2 | Partición | 70% entrenamiento / 30% prueba, estratificada por incumplimiento (misma tasa en ambos: 7.98%) | `R/02_modelo.R` |
| 3 | IV por variable | Cuantiles (3 o 5 grupos), con suavizado de 0.5 para evitar log(0) | `funciones_scoring.R` |
| 4 | Ajuste | `glm(..., family = binomial)`, usando $\ln(\text{ingreso})$ por su asimetría | `02_modelo.R` |
| 5 | Validación | AUC, Gini, KS, Brier, calibración, confusión; modelo de referencia con una sola variable | `02_modelo.R` |
| 6 | Scorecard | Base 600, odds 50:1, PDO 20 | `funciones_scoring.R` |
| 7 | Calificación y pérdida esperada | Escala del Proyecto 1; LGD = 45% | `02_modelo.R` |
| 8 | Verificación | 17 pruebas automáticas | `tests/pruebas.R` |

**Por qué simular y cómo se evita engañarse.** Con datos simulados se conoce el "mundo verdadero", así que se puede comprobar que el método lo recupera. Para no confundir *probar el método* con *probar un resultado real*, los resultados se presentan como demostración y el mismo código acepta datos reales (ver README).

---

## 5. Resultados e interpretación

### 5.1 Poder predictivo por variable (Information Value, entrenamiento)

| Variable | IV | Fuerza |
|---|---|---|
| atrasos_previos | 0.109 | media |
| ingreso_mensual | 0.102 | media |
| relacion_deuda_ingreso | 0.088 | débil |
| edad | 0.086 | débil |
| utilizacion_tarjeta | 0.062 | débil |
| vivienda_propia | 0.027 | débil |
| antiguedad_laboral | 0.022 | débil |
| plazo_meses | 0.015 | inútil |
| num_dependientes | 0.001 | inútil |

Ninguna variable es fuerte por sí sola, lo cual es típico del crédito de consumo. `num_dependientes` (sin efecto real) queda con IV ≈ 0, como debía. Nótese que `plazo_meses` tiene IV bajo pese a tener efecto real pequeño (0.012 por mes): el IV por grupos puede subestimar efectos pequeños.

### 5.2 Modelo logístico (entrenamiento, 14,000 filas)

| Término | Estimado | Odds ratio | Valor verdadero | p |
|---|---|---|---|---|
| edad | −0.0303 | 0.970 | −0.0250 | < 0.001 |
| log(ingreso) | −0.6599 | 0.517 | −0.6000 | < 0.001 |
| antigüedad laboral | −0.0344 | 0.966 | −0.0400 | < 0.001 |
| relación deuda/ingreso | 2.0998 | 8.165 | 2.2000 | < 0.001 |
| atrasos previos | 0.5677 | 1.764 | 0.5500 | < 0.001 |
| utilización de tarjeta | 1.2158 | 3.373 | 1.1000 | < 0.001 |
| vivienda propia | −0.4429 | 0.642 | −0.3500 | < 0.001 |
| plazo (meses) | 0.0131 | 1.013 | 0.0120 | < 0.001 |
| num. dependientes | −0.0198 | 0.980 | 0.0000 | 0.499 |

**Lectura:** los signos son los esperados (más deuda, atrasos y uso de tarjeta aumentan el riesgo; más ingreso, antigüedad y vivienda propia lo reducen). Cada atraso previo multiplica los momios de incumplir por 1.76; pasar de 0 a 1 en relación deuda/ingreso (todo su rango) los multiplica por 8.2. La variable de control no resulta significativa (p = 0.50). **Los 10 parámetros verdaderos caen dentro del IC 95%** del estimado (|z| máximo = 1.33).

### 5.3 Validación en la muestra de prueba (6,000 filas)

| Modelo | AUC | Gini | KS | Brier |
|---|---|---|---|---|
| Completo | 0.694 [0.671, 0.717] | 0.389 | 0.305 | 0.0697 |
| Solo atrasos previos | 0.593 | 0.187 | 0.169 | 0.0723 |
| Techo teórico (parámetros verdaderos) | 0.696 | — | — | — |

**Lectura:**
- El AUC de 0.69 es **moderado**, y es normal en crédito de consumo (suele estar entre 0.65 y 0.80). Lo importante es que el modelo logra prácticamente el **máximo posible** con estas variables (0.696).
- AUC en entrenamiento 0.714 vs. prueba 0.694: brecha de 0.02, sin sobreajuste importante.
- Con el umbral de Youden (PD ≥ 7.8%), el modelo identifica al 64.3% de los incumplimientos (sensibilidad) rechazando al 34.8% de los buenos (especificidad 65.2%). La precisión es de 13.8%: de cada 100 rechazados, ~14 habrían incumplido (la tasa base es 8%), es decir, un modelo útil pero no un "oráculo".

**Calibración por deciles (prueba):**

| Decil | PD predicha | Tasa observada |
|---|---|---|
| 1 | 1.78% | 2.67% |
| 5 | 5.58% | 5.33% |
| 8 | 10.12% | 10.67% |
| 10 | 22.88% | 22.17% |

La calibración es buena en los deciles altos (los que más importan para pérdidas). En el decil más bajo se observó más incumplimiento que el predicho (2.7% vs 1.8%), diferencia de ~1.6 errores estándar con 600 solicitudes: compatible con azar.

### 5.4 Scorecard, calificaciones y pérdida esperada

Puntajes en prueba: mínimo 473, mediana 566, máximo 654.

| Calificación | PD de la tabla | Solicitudes | PD media del modelo | Tasa observada |
|---|---|---|---|---|
| AA | 0.1% | 0 | — | — |
| A | 0.3% | 2 | 0.42% | 0.00% |
| BBB | 1.0% | 313 | 1.45% | 2.24% |
| BB | 3.5% | 2,388 | 3.75% | 4.27% |
| B | 9.0% | 2,638 | 9.02% | 8.72% |
| CCC | 25.0% | 659 | 22.20% | 21.24% |

La tasa observada **crece de forma monótona** con la calificación y se acerca a la PD de la tabla del Proyecto 1 en B y CCC. En las calificaciones altas la tabla subestima algo el riesgo (BBB: 2.2% observado vs. 1.0% de la tabla). AA y A casi no tienen solicitudes, por lo que no son concluyentes.

**Pérdida esperada de la cartera de prueba:** MXN 14,806,228 (modelo) vs. MXN 14,507,460 (realizada): razón **1.021**; es decir, el modelo sobreestima la pérdida en solo 2.1%.

---

## 6. Limitaciones y trabajo futuro

| Limitación | Mejora posible |
|---|---|
| Datos simulados | Repetir con datos reales (el código lo soporta) |
| Sin validación fuera de tiempo (todas las solicitudes se mezclan) | Entrenar con periodos anteriores y evaluar en los más recientes; estabilidad con el índice PSI |
| Efecto lineal en el logit, sin interacciones | Agrupar con WOE monótono; árboles o *gradient boosting* como comparación |
| No hay inferencia de rechazados (sesgo de selección) | Técnicas de *reject inference* |
| LGD fija y EAD = monto | Modelos propios de LGD y EAD (amortización) |
| Una sola partición entrenamiento/prueba | Validación cruzada |
| Posible discriminación por variables sensibles (edad, vivienda) | Revisión de equidad y de la regulación aplicable |
| PD a un solo horizonte | PD a 12 meses y de por vida (IFRS 9) |

---

## Referencias

- Hanley, J. A. y McNeil, B. J. (1982). The meaning and use of the area under a receiver operating characteristic (ROC) curve. *Radiology*, 143(1), 29–36.
- Hosmer, D. W., Lemeshow, S. y Sturdivant, R. X. (2013). *Applied Logistic Regression* (3.ª ed.). Wiley.
- Siddiqi, N. (2017). *Intelligent Credit Scoring* (2.ª ed.). Wiley.
- International Accounting Standards Board (2014). *IFRS 9 Financial Instruments*.
- Comité de Supervisión Bancaria de Basilea. *Basilea II: Convergencia internacional de medidas y normas de capital*.
- Brier, G. W. (1950). Verification of forecasts expressed in terms of probability. *Monthly Weather Review*, 78(1), 1–3.
