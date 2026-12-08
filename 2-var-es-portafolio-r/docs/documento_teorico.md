# Documento teórico y metodológico
## VaR y Expected Shortfall de un portafolio, con backtesting (R)

**Autor:** Alejandro Emiliano Gaytán Jaramillo · Actuaría y Ciencia de Datos, UMSNH

---

## Resumen

El proyecto compara cuatro formas de estimar el Valor en Riesgo (VaR) de un portafolio, calcula el Expected Shortfall (ES) y evalúa si los modelos son confiables mediante backtesting. Responde:

1. **¿Por qué?** Porque un modelo de riesgo que nadie valida da una falsa sensación de seguridad, y porque el método simple del Proyecto 1 (sumar VaR individuales) ignora la diversificación.
2. **¿Para qué?** Para elegir y justificar un método de medición de riesgo de mercado con evidencia estadística.
3. **¿Cómo?** Con VaR paramétrico, histórico y Monte Carlo, ES, y pruebas formales de Kupiec y Christoffersen (secciones 3 y 4).

---

## 1. El porqué

### 1.1 Contexto

Un portafolio de inversión (de un banco, un fondo o las reservas de una aseguradora) pierde valor cuando los precios se mueven en contra. El **VaR** resume ese riesgo en un número: *"con 95% de confianza, no se perderá más de X en un día"*. Es la medida estándar en la gestión de riesgos y en el cálculo de requerimientos de capital.

### 1.2 Tres problemas que motivan el proyecto

1. **Diversificación ignorada.** En el Proyecto 1 el VaR de un portafolio se calculó sumando los VaR de sus posiciones, lo que equivale a suponer que todos los activos caen a la vez (correlación = 1). Es una cota superior, pero ¿qué tan lejos queda del riesgo real?
2. **El VaR no describe la cola.** Dice dónde empieza la pérdida extrema, no qué tan grande es una vez superado ese punto. Dos portafolios con el mismo VaR pueden tener pérdidas extremas muy distintas. El **ES** responde a esta limitación.
3. **Un modelo no validado no es un modelo.** Si el VaR al 99% se supera el 5% de los días, el modelo subestima el riesgo aunque sus fórmulas sean correctas. Por eso la regulación (Basilea) exige backtesting.

## 2. El para qué

### 2.1 Objetivo general
Estimar y validar el riesgo de mercado de un portafolio comparando métodos de VaR y ES.

### 2.2 Objetivos específicos
1. Calcular el VaR a 1 día al 95% y 99% con cuatro métodos, y el ES con tres.
2. Cuantificar la sobreestimación de la suma de VaR individuales frente al VaR con covarianzas.
3. Comparar la cola que estima el supuesto normal contra la observada (histórica).
4. Hacer backtesting con ventana móvil de 250 días y evaluar frecuencia de excepciones (Kupiec), independencia (Christoffersen) y zona de Basilea.
5. Garantizar la corrección del código con pruebas automáticas.

### 2.3 Impacto
Quien administra el portafolio puede decidir con evidencia qué modelo usar, cuánto capital reservar y cuándo un modelo debe revisarse.

---

## 3. Fundamento teórico

### 3.1 Notación
Sea $V$ el valor del portafolio, $w_i$ el peso del activo $i$ y $r_{i,t}=\ln(P_{i,t}/P_{i,t-1})$ su rendimiento logarítmico. El rendimiento simple del portafolio con pesos constantes es $r_{p,t}=\sum_i w_i\,(e^{r_{i,t}}-1)$ y la **pérdida** es $L_t=-r_{p,t}$ (positiva cuando se pierde).

### 3.2 VaR y ES

$$\text{VaR}_\alpha = \inf\{\,l : P(L > l)\le 1-\alpha\,\}, \qquad \text{ES}_\alpha = E\,[\,L \mid L \ge \text{VaR}_\alpha\,]$$

El VaR es un **cuantil** de la distribución de pérdidas; el ES es la pérdida **promedio dentro de la cola** más allá del VaR. Por construcción $\text{ES}_\alpha \ge \text{VaR}_\alpha$.

Una propiedad importante (Artzner et al., 1999; Acerbi y Tasche, 2002): el **ES es una medida coherente** (subaditiva: el riesgo de un portafolio no excede la suma de los riesgos de sus partes), mientras que el **VaR no lo es en general**. Para distribuciones elípticas como la normal sí cumple subaditividad, lo que justifica usar la suma de VaR como cota superior en el caso normal.

### 3.3 Métodos de estimación

**(a) Suma de VaR individuales.** $\text{VaR}^{suma}=\sum_i V w_i\, z_\alpha\,\sigma_i$. Equivale a correlación $\rho_{ij}=1$.

**(b) Normal con covarianzas (delta-normal).** Con rendimientos normales de media cero:

$$\sigma_p^2=w^\top \Sigma\, w=\sum_i\sum_j w_i w_j\,\sigma_i\sigma_j\,\rho_{ij},\qquad \text{VaR}=V\,z_\alpha\,\sigma_p,\qquad \text{ES}=V\,\sigma_p\,\frac{\varphi(z_\alpha)}{1-\alpha}$$

donde $z_\alpha=\Phi^{-1}(\alpha)$ ($z_{0.95}=1.645$, $z_{0.99}=2.326$) y $\varphi$ es la densidad normal estándar. Como $\rho_{ij}\le 1$, se cumple $w^\top\Sigma w \le (\sum_i w_i\sigma_i)^2$, y por tanto **VaR con covarianzas ≤ suma de VaR**. La diferencia es el **beneficio de la diversificación**.

*Deducción del ES normal:* $E[L\mid L\ge \text{VaR}]=\frac{\sigma}{1-\alpha}\int_{z_\alpha}^{\infty} x\,\varphi(x)\,dx=\frac{\sigma\,\varphi(z_\alpha)}{1-\alpha}$.

**(c) Simulación histórica.** Sin suponer distribución: $\text{VaR}$ = cuantil empírico $\alpha$ de las pérdidas observadas y ES = promedio de las pérdidas mayores o iguales a ese cuantil. Captura colas gruesas, pero necesita muchos datos (con 250 días y $\alpha=99\%$, el ES se apoya en ~2 o 3 observaciones).

**(d) Monte Carlo.** Se simulan $n$ vectores de rendimientos $X = Z\,C$ con $Z\sim N(0,I)$ y $C$ la factorización de Cholesky de $\Sigma$ ($C^\top C=\Sigma$), de modo que $\text{Cov}(X)=\Sigma$. Se calcula la pérdida de cada escenario y su cuantil/promedio de cola. Con rendimientos normales converge al método (b); su valor es que permite extender el modelo (otras distribuciones, activos no lineales).

**(e) EWMA (RiskMetrics).** Varianza con pesos exponenciales que da más importancia a datos recientes:

$$\hat\sigma_t^2=\lambda\,\hat\sigma_{t-1}^2+(1-\lambda)\,r_{p,t-1}^2,\qquad \lambda=0.94\ \text{(datos diarios)},\qquad \text{VaR}_t=z_\alpha\,\hat\sigma_t$$

Reacciona más rápido que una ventana fija cuando cambia la volatilidad.

### 3.4 Backtesting

Una **excepción** ocurre cuando la pérdida real supera el VaR pronosticado. Si el modelo es correcto, el indicador $I_t=\mathbf{1}\{L_t>\text{VaR}_t\}$ cumple dos propiedades: tasa de excepciones $p=1-\alpha$ y excepciones **independientes** entre días.

**Prueba de Kupiec (POF, 1995).** $H_0: P(I_t=1)=p$. Con $x$ excepciones en $N$ días y $\hat p=x/N$:

$$LR_{POF}=-2\ln\!\left[\frac{(1-p)^{N-x}\,p^{x}}{(1-\hat p)^{N-x}\,\hat p^{x}}\right]\ \sim\ \chi^2_1$$

**Prueba de independencia de Christoffersen (1998).** $H_0$: la probabilidad de excepción hoy no depende de si hubo excepción ayer. Con $n_{ij}$ = número de transiciones del estado $i$ al $j$, $\pi_{01}=\frac{n_{01}}{n_{00}+n_{01}}$, $\pi_{11}=\frac{n_{11}}{n_{10}+n_{11}}$ y $\pi=\frac{n_{01}+n_{11}}{n}$:

$$LR_{ind}=-2\ln\!\left[\frac{(1-\pi)^{n_{00}+n_{10}}\,\pi^{n_{01}+n_{11}}}{(1-\pi_{01})^{n_{00}}\pi_{01}^{n_{01}}(1-\pi_{11})^{n_{10}}\pi_{11}^{n_{11}}}\right]\ \sim\ \chi^2_1$$

Rechazar significa que las excepciones **se agrupan** (típico de un modelo que reacciona tarde a la volatilidad).

**Semáforo de Basilea (1996).** Para VaR 99% y 250 días: **verde** 0 a 4 excepciones, **amarillo** 5 a 9, **rojo** 10 o más (en amarillo y rojo el regulador exige cargos adicionales de capital).

**Comparaciones múltiples.** Se hacen 12 pruebas al 5% (2 pruebas × 6 combinaciones). Aun con modelos perfectos se esperaría rechazar alrededor de 0.6 de ellas por azar; por eso un rechazo aislado se interpreta con cautela.

---

## 4. Metodología paso a paso

| # | Paso | Detalle | Archivo |
|---|---|---|---|
| 1 | Datos | Simulación de 1,043 días hábiles (1-jul-2021 a 30-jun-2025) de 4 instrumentos con correlaciones, colas gruesas (t de Student, 5 g.l.) y volatilidad que se agrupa (factor AR(1) con persistencia 0.98) | `R/01_generar_datos.R` |
| 2 | Rendimientos | Logarítmicos por activo; simple para el portafolio con pesos constantes | `funciones_riesgo.R` |
| 3 | Portafolio | Mismos valores de mercado del Proyecto 1 (MXN 3,335,311.10): WALMEX 13.3%, CEMEXCPO 15.8%, MBONO34 51.4%, USDMXN 19.5% | `02_analisis.R` |
| 4 | VaR/ES estático | Cuatro métodos con toda la muestra, a 95% y 99% | `02_analisis.R` |
| 5 | Backtesting | Para cada día *t*, estimar con la ventana *t−250 … t−1* y comparar contra la pérdida de *t* (792 días evaluados) | `02_analisis.R` |
| 6 | Pruebas estadísticas | Kupiec, Christoffersen y semáforo de Basilea | `funciones_riesgo.R` |
| 7 | Verificación del código | 11 pruebas automáticas | `tests/pruebas.R` |

**Por qué simular.** Con datos simulados se controla el "mundo verdadero": se sabe que hay colas gruesas y agrupamiento de volatilidad, y se puede evaluar si cada método lo detecta. Es una práctica estándar para comparar modelos. El mismo código acepta precios reales (ver README).

**Sin información del futuro.** El pronóstico del día *t* usa solo datos hasta *t−1*.

---

## 5. Resultados e interpretación

### 5.1 VaR y ES a 1 día (MXN, portafolio de 3,335,311.10)

| Nivel | Método | VaR | VaR % | ES | ES % |
|---|---|---|---|---|---|
| 95% | Suma de VaR individuales | 56,506.22 | 1.69% | — | — |
| 95% | Normal con covarianzas | 34,484.52 | 1.03% | 43,244.97 | 1.30% |
| 95% | Simulación histórica | 31,518.76 | 0.95% | 44,665.55 | 1.34% |
| 95% | Monte Carlo normal | 33,682.05 | 1.01% | 42,212.99 | 1.27% |
| 99% | Suma de VaR individuales | 79,917.82 | 2.40% | — | — |
| 99% | Normal con covarianzas | 48,772.11 | 1.46% | 55,876.48 | 1.68% |
| 99% | Simulación histórica | 48,872.35 | 1.47% | 67,859.16 | 2.03% |
| 99% | Monte Carlo normal | 47,329.01 | 1.42% | 54,439.63 | 1.63% |

**Lectura:**

1. **Diversificación.** La suma de VaR individuales sobreestima el VaR con covarianzas en **63.9%** (95%) y **63.9%** (99%, 79,918 vs 48,772). Esto confirma que la limitación del Proyecto 1 no era menor: con correlaciones de 0.5 a −0.35 entre activos, ignorar la diversificación aumenta el capital requerido en cerca de 64%.
2. **Colas gruesas.** Al 99% el VaR normal (48,772) y el histórico (48,872) son casi idénticos, pero el **ES histórico (67,859) es 21% mayor que el ES normal (55,876)**; es decir, el ES normal queda 17.7% por debajo del histórico. El VaR "no ve" la cola; el ES sí. Esto es consecuencia de que los datos tienen colas más gruesas que la normal.
3. **Monte Carlo ≈ normal.** Con rendimientos normales, Monte Carlo reproduce el VaR paramétrico (diferencia dentro de 3%, verificada en las pruebas).

### 5.2 Backtesting (792 días evaluados, ventana de 250 días)

| Nivel | Método | Excepciones | Tasa obs. | Esperada | Kupiec (p) | Christoffersen (p) | Basilea (últ. 250 d) |
|---|---|---|---|---|---|---|---|
| 95% | Normal (cov) | 30 | 3.79% | 5% | 0.103 | 0.444 | — |
| 95% | Histórico | 41 | 5.18% | 5% | 0.820 | 0.549 | — |
| 95% | EWMA | 42 | 5.30% | 5% | 0.698 | 0.869 | — |
| 99% | Normal (cov) | 10 | 1.26% | 1% | 0.475 | 0.613 | amarillo (6) |
| 99% | Histórico | 7 | 0.88% | 1% | 0.738 | 0.724 | verde (3) |
| 99% | EWMA | 13 | 1.64% | 1% | 0.097 | **0.015** | amarillo (6) |

**Lectura:**

- Ninguna prueba de Kupiec rechaza al 5%: las tasas de excepciones son compatibles con las esperadas. El normal al 95% tiende a sobreestimar el riesgo (3.8% de excepciones vs 5%).
- El **EWMA al 99%** tiene la tasa más alta (1.64%) y **sus excepciones se agrupan** (Christoffersen p = 0.015). Es un resultado **contraintuitivo** que conviene reportar: se esperaba que EWMA reaccionara mejor a la volatilidad cambiante. Una explicación plausible (no comprobada aquí) es que, al suponer normalidad, subestima las colas extremas, y esos golpes extremos tienden a llegar juntos. Dado el punto sobre comparaciones múltiples (3.4), este rechazo aislado debe verse como una señal a investigar, no como una conclusión firme.
- Semáforo de Basilea al 99% en los últimos 250 días: el histórico queda en **verde**; el normal y el EWMA en **amarillo**.

### 5.3 Conclusión de los resultados
No hay un método universalmente mejor. El histórico fue el más fiel en frecuencia de excepciones y en la cola, pero requiere datos suficientes; el normal es simple y estable pero subestima la severidad de la cola; el EWMA es sensible a la volatilidad reciente pero hereda la normalidad. El **ES** aporta información que el VaR no muestra.

---

## 6. Limitaciones y trabajo futuro

| Limitación | Mejora posible |
|---|---|
| Datos simulados | Repetir con precios reales (el código ya lo soporta) |
| Pesos constantes, horizonte de 1 día | Horizontes de 10 días; costos de rebalanceo |
| Monte Carlo normal | Monte Carlo con t de Student o cópulas |
| EWMA univariado (sobre el portafolio) | EWMA multivariado; GARCH |
| Backtesting solo de VaR | Backtesting de ES (p. ej. Acerbi–Székely) |
| Una sola simulación | Muchas réplicas para medir la potencia de las pruebas |
| Una ganancia extrema (+4.7%) en la muestra | Es azar de la simulación; no afecta al VaR (cola de pérdidas) |

---

## Referencias

- Acerbi, C. y Tasche, D. (2002). On the coherence of expected shortfall. *Journal of Banking & Finance*, 26(7), 1487–1503.
- Artzner, P., Delbaen, F., Eber, J.-M. y Heath, D. (1999). Coherent measures of risk. *Mathematical Finance*, 9(3), 203–228.
- Basel Committee on Banking Supervision (1996). *Supervisory framework for the use of "backtesting" in conjunction with the internal models approach to market risk capital requirements*.
- Christoffersen, P. (1998). Evaluating interval forecasts. *International Economic Review*, 39(4), 841–862.
- Jorion, P. *Value at Risk: The New Benchmark for Managing Financial Risk*. McGraw-Hill.
- J.P. Morgan/Reuters (1996). *RiskMetrics — Technical Document* (4.ª ed.).
- Kupiec, P. (1995). Techniques for verifying the accuracy of risk measurement models. *Journal of Derivatives*, 3(2), 73–84.
