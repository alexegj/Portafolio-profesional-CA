# Documento teórico y metodológico
## Sistema de Gestión de Riesgos Financieros en SQL

**Autor:** Alejandro Emiliano Gaytán Jaramillo · Actuaría y Ciencia de Datos, UMSNH
**Materia de origen:** Administración y manejo de bases de datos (proyecto individual)

---

## Resumen

Este documento justifica y explica un sistema de bases de datos para gestionar **riesgo de crédito** y **riesgo de mercado**. Responde a tres preguntas:

1. **¿Por qué?** Porque medir riesgo exige datos íntegros, y una base mal diseñada contamina cualquier modelo que se construya encima (sección 1).
2. **¿Para qué?** Para tener, en un solo sistema consultable, la pérdida esperada de una cartera de créditos y el VaR de portafolios de inversión, con reglas de negocio que la propia base hace cumplir (sección 2).
3. **¿Cómo?** Con diseño relacional normalizado, restricciones de integridad, transacciones ACID y consultas SQL que implementan las fórmulas de riesgo, cuyo fundamento se desarrolla en la sección 3 y la metodología paso a paso en la sección 4.

Los datos son simulados. Fecha de corte: 30 de junio de 2025.

---

## 1. El porqué: problemática y contexto

### 1.1 El riesgo se mide con datos

Los bancos, las aseguradoras y los fondos de inversión toman riesgos como parte de su negocio. Dos de los más importantes son:

- **Riesgo de crédito:** que una contraparte no pague lo que debe (créditos otorgados, bonos corporativos, reaseguradores).
- **Riesgo de mercado:** que cambien los precios (acciones, bonos, tipo de cambio) y baje el valor de un portafolio.

Una aseguradora tiene ambos: invierte sus reservas técnicas en un portafolio (mercado) y depende de que emisores y reaseguradores cumplan (crédito). Por eso la regulación pide medirlos: IFRS 9 exige reservar pérdidas crediticias esperadas, Basilea fija una definición de incumplimiento y requerimientos de capital, y en México la Ley de Instituciones de Seguros y de Fianzas (LISF) establece el Requerimiento de Capital de Solvencia (RCS), que considera, entre otros, los riesgos de mercado y de crédito.

### 1.2 El problema de fondo: la calidad de los datos

Cualquier métrica de riesgo es tan buena como los datos de los que sale. Si la base permite un crédito con monto negativo, una contraparte duplicada, un precio repetido para el mismo día o una cuota de un crédito que no existe, la pérdida esperada o el VaR calculados serán incorrectos sin que nadie lo note. Además, si el saldo de un crédito se guarda como dato y se olvida actualizarlo al registrar un pago, la base se contradice a sí misma.

**Problema que resuelve este proyecto:** diseñar una base de datos donde (a) la información de riesgo esté ordenada sin redundancias, (b) los datos inválidos sean rechazados por la propia base y (c) las métricas de riesgo se calculen siempre de la misma manera, a partir de una sola fuente.

### 1.3 Por qué SQL y no solo una hoja de cálculo

En una hoja de cálculo es fácil copiar un valor, romper una fórmula o tener dos versiones de la misma cartera. Una base relacional ofrece integridad referencial, control de errores, transacciones y consultas repetibles; además es la fuente de datos habitual de los modelos que después se construyen en Python o R. Para un actuario, saber consultar y diseñar datos es una competencia de primera línea.

---

## 2. El para qué: objetivos e impacto

### 2.1 Objetivo general

Construir y validar un sistema relacional que almacene la información de una cartera de crédito y de portafolios de inversión, y que permita calcular con SQL las principales métricas de riesgo.

### 2.2 Objetivos específicos

1. Modelar el problema con un diagrama entidad-relación y normalizarlo hasta tercera forma normal (3FN).
2. Implementar el esquema con tipos de datos adecuados y restricciones de integridad, y **comprobar** que rechaza datos inválidos.
3. Calcular con SQL: pérdida esperada, etapas de riesgo (estilo IFRS 9), mora, concentración, volatilidad y VaR.
4. Garantizar con una transacción que una compra no rebase el límite de exposición del portafolio, aun con operaciones simultáneas.
5. Justificar con evidencia (`EXPLAIN`) las decisiones de optimización.

### 2.3 Usuarios e impacto

| Usuario | Pregunta que puede contestar |
|---|---|
| Área de crédito | ¿Qué créditos están en mora? ¿Cuánto se espera perder? ¿En qué sector estamos concentrados? |
| Área de inversiones / riesgos de mercado | ¿Qué instrumento es más volátil? ¿Cuánto podría perder cada portafolio en un día? ¿Cuánto del límite se usó? |
| Dirección | Un resumen ejecutivo único con cartera, pérdida esperada y valor de portafolios (consulta 15) |

El impacto práctico es pasar de "revisar archivos sueltos" a **una sola fuente de verdad** con reglas que se hacen cumplir automáticamente.

---

## 3. Fundamento teórico (el cómo, parte 1)

### 3.1 Modelo relacional y diseño conceptual

El modelo relacional (Codd, 1970) representa los datos como relaciones (tablas) conectadas mediante llaves. Una **llave primaria (PK)** identifica cada fila y una **llave foránea (FK)** apunta a la PK de otra tabla. Las relaciones entre entidades tienen **cardinalidad** 1:N o M:N; una M:N se resuelve con una **tabla intermedia**.

En este proyecto:

- `contraparte` → `credito` → `pago_credito` es una cadena 1:N (un cliente tiene varios créditos y cada crédito varias cuotas).
- `portafolio` e `instrumento` son M:N (un portafolio tiene varios instrumentos y un instrumento está en varios portafolios). Se resuelve con `posicion`, que además guarda atributos propios de la relación: cantidad, precio de compra y fecha.
- `calificacion` es un catálogo pequeño que guarda la probabilidad de incumplimiento (PD) de cada nota.

(Diagrama en [`img/diagrama_er.png`](img/diagrama_er.png).)

### 3.2 Normalización

La normalización elimina redundancia y anomalías de actualización con base en **dependencias funcionales**: $X \rightarrow Y$ significa que el valor de $X$ determina el de $Y$.

| Forma normal | Condición | Aplicación en el proyecto |
|---|---|---|
| **1FN** | Cada celda guarda un valor atómico; no hay grupos repetidos | Las cuotas son filas de `pago_credito`, no una lista dentro de `credito`; un precio por instrumento y día |
| **2FN** | Cada atributo no llave depende de **toda** la llave | En `precio_diario`, con llave $(id\_instrumento, fecha)$, `precio_cierre` depende de ambas columnas a la vez |
| **3FN** | No hay dependencias transitivas: nada depende de otro atributo no llave | Si `contraparte` guardara `codigo` y `prob_incumplimiento`, tendríamos $id\_contraparte \rightarrow codigo \rightarrow PD$. Se separa en `calificacion` |

**Principio adicional: no guardar lo que se puede calcular.** Saldo, días de atraso, etapa, valor de mercado, volatilidad y VaR son funciones de otros datos. Guardarlos duplicaría información (si cambia un pago habría que actualizar también el saldo). Se calculan en **vistas**.

*Decisión de diseño:* `sector` e `instrumento.tipo` se guardan como texto / `ENUM`. No viola la 3FN porque el nombre del sector no determina ninguna otra columna; si cada sector necesitara atributos propios (por ejemplo un límite por sector), habría que separarlo en un catálogo.

### 3.3 Integridad y transacciones (propiedades ACID)

La **integridad** se declara en el esquema para que la base la haga cumplir sin depender de cada programa que la use:

| Restricción | Evita | Ejemplo |
|---|---|---|
| `PRIMARY KEY`, `UNIQUE` | Filas duplicadas | RFC único; `(id_credito, num_cuota)` único |
| `FOREIGN KEY` | Datos huérfanos | Un crédito de una contraparte inexistente |
| `CHECK` | Valores fuera de dominio | `monto > 0`, $0 \le PD \le 1$, $0 \le LGD \le 1$ |
| `NOT NULL`, `ENUM` | Campos vacíos o fuera de lista | Tipo de instrumento |

Una **transacción** agrupa operaciones que se ejecutan "todas o ninguna". El término **ACID** (Haerder y Reuter, 1983) resume sus propiedades:

- **A**tomicidad: si algo falla, `ROLLBACK` deja todo como estaba.
- **C**onsistencia: la base pasa de un estado válido a otro válido (se respetan las restricciones).
- **A**islamiento: transacciones simultáneas no se estorban. Aquí se usa `SELECT … FOR UPDATE`, que bloquea la fila del portafolio: dos compras concurrentes no pueden rebasar juntas el límite (sin el bloqueo, ambas leerían el mismo monto invertido y las dos pasarían la validación).
- **D**urabilidad: lo confirmado con `COMMIT` permanece.

Se usa el motor **InnoDB** porque soporta llaves foráneas y transacciones.

### 3.4 Riesgo de crédito: pérdida esperada

Para una exposición $i$, la **pérdida esperada** (EL) se descompone en tres parámetros:

$$EL_i = PD_i \times LGD_i \times EAD_i$$

| Parámetro | Significado | Cómo se obtiene en el proyecto |
|---|---|---|
| **PD** (probability of default) | Probabilidad de que la contraparte incumpla | De la calificación: AA = 0.1%, A = 0.3%, BBB = 1%, BB = 3.5%, B = 9%, CCC = 25% |
| **LGD** (loss given default) | Fracción de la exposición que se pierde si hay incumplimiento (depende de garantías) | Dato de cada crédito (35% a 60%) |
| **EAD** (exposure at default) | Cuánto se debe al momento del incumplimiento | $EAD = \text{monto} - \sum \text{capital de cuotas pagadas}$ |

La fórmula sale de aplicar la esperanza a la pérdida $L = \mathbf{1}_{\{default\}} \cdot LGD \cdot EAD$ y suponer LGD y EAD constantes: $E[L] = P(default) \cdot LGD \cdot EAD$.

**Etapas de riesgo (IFRS 9).** IFRS 9 clasifica la cartera según su deterioro:

| Etapa | Criterio usado aquí | Base en IFRS 9 |
|---|---|---|
| 1 | Menos de 30 días de atraso | Sin aumento significativo de riesgo |
| 2 | 30 a 89 días de atraso | Presunción refutable de aumento significativo de riesgo con más de 30 días de atraso (párr. 5.5.11) |
| 3 | 90 días o más | Presunción refutable de incumplimiento a los 90 días (párr. B5.5.37; misma regla que Basilea). Aquí se usa **PD = 100%** |

*Simplificación:* IFRS 9 pide pérdida esperada a 12 meses en la etapa 1 y a toda la vida del crédito en las etapas 2 y 3. Este proyecto usa la PD de la calificación como una sola cifra para las etapas 1 y 2, y no descuenta flujos. Es una aproximación didáctica, no un modelo de reservas regulatorio.

### 3.5 Riesgo de mercado: volatilidad y Valor en Riesgo

**Rendimiento logarítmico.** Con precios de cierre $P_t$:

$$r_t = \ln\!\left(\frac{P_t}{P_{t-1}}\right)$$

Se usa porque los rendimientos logarítmicos se suman en el tiempo ($r_{t \to t+k} = \sum r$) y porque se comportan mejor estadísticamente que los porcentuales. En SQL se obtiene con la función de ventana `LAG()`.

**Volatilidad.** Es la desviación estándar muestral de los rendimientos:

$$\hat\sigma_{d} = \sqrt{\frac{1}{n-1}\sum_{t=1}^{n}(r_t-\bar r)^2}$$

Si los rendimientos diarios son independientes e idénticamente distribuidos, la varianza crece linealmente con el tiempo, así que la volatilidad se **anualiza** con $\hat\sigma_{a} = \hat\sigma_{d}\sqrt{252}$ (252 días hábiles).

**VaR paramétrico (RiskMetrics).** El VaR a nivel de confianza $\alpha$ y horizonte $h$ es la pérdida que no se superará con probabilidad $\alpha$. Si el rendimiento diario se aproxima como normal con media cero y desviación $\sigma$:

$$\text{VaR}_{\alpha,h} = V \cdot z_{\alpha} \cdot \sigma \cdot \sqrt{h}$$

donde $V$ es el valor de la posición y $z_{\alpha}=\Phi^{-1}(\alpha)$. Para $\alpha = 95\%$, $z_{0.95}=1.645$; con $h = 1$ día queda $\text{VaR} = V \cdot 1.645 \cdot \sigma_d$.

**Agregación por portafolio.** El proyecto suma los VaR individuales. Esto equivale a suponer correlación 1 entre todas las posiciones. Con $w_i$ los pesos y $\rho_{ij}$ las correlaciones:

$$\sigma_p^2=\sum_i\sum_j w_i w_j \sigma_i \sigma_j \rho_{ij}\;\le\;\Big(\sum_i w_i\sigma_i\Big)^2 \quad(\text{pues } \rho_{ij}\le 1)$$

Por lo tanto $\text{VaR}_p \le \sum_i \text{VaR}_i$: la suma es una **cota superior conservadora** que ignora la diversificación. Un cálculo completo usaría la matriz de covarianzas (se deja como trabajo futuro).

**Concentración.** El peso de cada instrumento en su portafolio es $w_i = V_i / \sum_j V_j$; se calcula con `SUM() OVER (PARTITION BY …)`. Un peso de 100% en un solo instrumento indica falta de diversificación.

### 3.6 Optimización: índices

Un índice (estructura de árbol B) acelera filtros porque evita recorrer toda la tabla, pero solo conviene cuando el filtro es **selectivo** (devuelve pocas filas). Si el filtro devuelve una fracción grande de la tabla, recorrerla completa puede ser más barato que saltar entre el índice y la tabla. `EXPLAIN` muestra el plan del optimizador (`type = ALL` es recorrido completo; `type = range` usa el índice). El proyecto **mide** el efecto en lugar de suponerlo.

---

## 4. Metodología paso a paso (el cómo, parte 2)

| # | Paso | Qué se hizo | Archivo |
|---|---|---|---|
| 1 | Análisis del problema | Se definió qué necesita saber el negocio (sección 2) y qué entidades intervienen | — |
| 2 | Diseño conceptual | Diagrama entidad-relación: 8 entidades en tres grupos (crédito, mercado, catálogo) | `docs/img/diagrama_er.png` |
| 3 | Normalización | Revisión de 1FN, 2FN y 3FN; se decidió no guardar datos calculables | sección 3.2 |
| 4 | Implementación física | Tipos de datos: `DECIMAL` para dinero, precios y tasas (nunca `FLOAT`, por errores de redondeo); `DATE`; `ENUM`; `AUTO_INCREMENT`; motor InnoDB | `sql/01_esquema.sql` |
| 5 | Datos de prueba | Simulación: 84 precios (caminata aleatoria, 4 instrumentos, jun-2025), 10 contrapartes, 9 créditos, 102 cuotas, 3 portafolios, 6 posiciones. Se incluyeron a propósito casos sanos, con atraso, en incumplimiento y uno liquidado | `sql/02_datos.sql`, `data/` |
| 6 | Vistas | Se encapsulan los cálculos de saldo (EAD), atraso, etapa y pérdida esperada | `sql/03_vistas_indices.sql` |
| 7 | Consultas | 15 consultas (1–7 mercado, 8–15 crédito) | `sql/04_…`, `sql/05_…` |
| 8 | Validación de integridad | 8 inserciones/borrados inválidos que la base debe rechazar | `sql/07_pruebas_integridad.sql` |
| 9 | Transacciones | Procedimiento con `START TRANSACTION`, `FOR UPDATE`, `SIGNAL`, `EXIT HANDLER` y 6 pruebas | `sql/06_…`, `sql/08_…` |
| 10 | Optimización | 2 índices + `EXPLAIN` con y sin índice | `sql/03_vistas_indices.sql` |
| 11 | Análisis e interpretación | Lectura de resultados y limitaciones | secciones 5 y 6 |

**Sobre los datos de prueba.** Se simularon para controlar los casos que se quería probar (mora, incumplimiento, liquidación, concentración). Los tickers corresponden a instrumentos reales; los precios no.

**Validación.** Cada afirmación de este documento se puede reproducir con `./run_all.sh` (ver README). Las pruebas de integridad y de transacciones dejan evidencia explícita: los 8 rechazos esperados y los 3 `ROLLBACK`.

---

## 5. Resultados e interpretación (corte: 30-jun-2025)

### 5.1 Riesgo de crédito

| Indicador | Valor |
|---|---|
| Créditos activos | 8 |
| Cartera (EAD total) | \$3,768,146.69 |
| Pérdida esperada total | \$374,069.59 (≈ 9.9% de la cartera) |

| Etapa | Créditos | Saldo | Pérdida esperada |
|---|---|---|---|
| 1 | 5 | \$2,781,940.60 | \$19,976.51 |
| 2 | 1 | \$390,276.69 | \$17,562.45 |
| 3 | 2 | \$595,929.40 | \$336,530.63 |

**Lectura:** los 2 créditos en etapa 3 son solo el 15.8% del saldo, pero concentran el **90%** de la pérdida esperada. La razón es matemática: en etapa 3 la PD pasa a 100%, así que $EL = LGD \times EAD$. Por eso la detección temprana de mora (consulta 10) es la palanca más importante. El sector Industria concentra 32.8% de la cartera, y con solo 8 créditos un cliente mueve mucho el total.

### 5.2 Riesgo de mercado

| Instrumento | Volatilidad anual | Peor caída diaria |
|---|---|---|
| CEMEXCPO | 56.24% | −10.50% (10-jun) |
| WALMEX | 25.26% | −2.95% (4-jun) |
| USDMXN | 12.97% | −1.63% (23-jun) |
| MBONO34 | 5.57% | −0.87% (10-jun) |

| Portafolio | Valor de mercado | VaR 95% 1 día | VaR / valor | % de su límite usado (costo) |
|---|---|---|---|---|
| Renta Variable | \$968,683.20 | \$42,221.52 | 4.36% | 70.48% |
| Cobertura Cambiaria | \$651,969.50 | \$8,760.81 | 1.34% | 84.40% |
| Renta Fija | \$1,714,658.40 | \$9,896.30 | 0.58% | 84.92% |

**Lectura:** el riesgo no es lo mismo que el uso del límite. Renta Fija usa casi 85% de su límite pero tiene el VaR relativo más bajo; Renta Variable usa menos límite pero es la más riesgosa. Además, Cobertura Cambiaria y Renta Fija están 100% en un solo instrumento (sin diversificación).

### 5.3 Resultados de las pruebas de ingeniería

- **Integridad:** las 8 operaciones inválidas fueron rechazadas (errores 1062, 1452, 1451 y violaciones de `CHECK`).
- **Transacciones:** de 4 intentos de compra, solo la válida se confirmó (`total_posiciones = 7`); los otros 3 hicieron `ROLLBACK` sin dejar rastro.
- **Índices:** el índice por fecha de vencimiento baja las filas revisadas de 102 a 8 en una consulta selectiva. En la consulta de todas las cuotas vencidas sin pagar, el optimizador **no lo usa** porque 69 de 102 cuotas ya vencieron: confirma que un índice solo ayuda con filtros selectivos.

---

## 6. Limitaciones y trabajo futuro

| Limitación | Efecto | Mejora posible |
|---|---|---|
| Datos simulados | Los resultados son demostrativos | Cargar datos reales anonimizados |
| VaR como suma de VaR individuales (ρ = 1) | Sobreestima el riesgo del portafolio | VaR con matriz de covarianzas o simulación histórica |
| Volatilidad con 20 rendimientos | Estimación muy ruidosa: el error estándar relativo de una desviación estándar muestral normal es ≈ $1/\sqrt{2(n-1)} \approx 16\%$ | Ventana de al menos 250 días |
| Supuesto de normalidad | Subestima colas gruesas (ver CEMEXCPO, −10.5% en un día con σ diaria de 3.5%) | VaR histórico, Expected Shortfall |
| PD única por calificación; LGD fija; sin descuento | No es un modelo IFRS 9 completo | PD a 12 meses y de por vida, matrices de transición, flujos descontados |
| Sin pagos parciales, intereses moratorios ni garantías | Cartera simplificada | Tabla de garantías y pagos parciales |
| Límite comparado contra costo, no contra valor de mercado | Puede subestimar la exposición actual | Comparar contra valor de mercado |
| Fecha de corte fija en las vistas | Reproducible pero no dinámico | Parametrizar con la fecha actual |

---

## 7. Conclusiones

El sistema cumple sus objetivos: ordena la información de riesgo de crédito y de mercado sin redundancia (3FN), rechaza datos incorrectos mediante restricciones y transacciones, y calcula métricas reales (pérdida esperada, etapas, volatilidad, VaR) con SQL. Las principales lecciones fueron:

1. **Separar lo guardado de lo calculable** mantiene la base limpia: el estatus de un crédito se deduce de sus cuotas y nunca queda desactualizado.
2. **Un índice se justifica midiendo**, no suponiendo: `EXPLAIN` mostró un caso donde ayuda y otro donde no.
3. **Las reglas de negocio críticas** (no rebasar un límite) deben ir en una transacción con bloqueo, no en la aplicación.
4. **Un pequeño grupo de créditos en mora puede concentrar casi toda la pérdida esperada**, y el nivel de uso de límite no equivale a nivel de riesgo.

---

## Referencias

- Codd, E. F. (1970). A relational model of data for large shared data banks. *Communications of the ACM*, 13(6), 377–387.
- Haerder, T. y Reuter, A. (1983). Principles of transaction-oriented database recovery. *ACM Computing Surveys*, 15(4), 287–317.
- Hull, J. C. *Risk Management and Financial Institutions*. Wiley.
- Jorion, P. *Value at Risk: The New Benchmark for Managing Financial Risk*. McGraw-Hill.
- International Accounting Standards Board (2014). *IFRS 9 Financial Instruments*.
- J.P. Morgan/Reuters (1996). *RiskMetrics — Technical Document* (4.ª ed.).
- Comité de Supervisión Bancaria de Basilea. *Basilea II: Convergencia internacional de medidas y normas de capital*.
- Ley de Instituciones de Seguros y de Fianzas (LISF), México, 2013.
- Oracle. *MySQL 8.0 Reference Manual* (CHECK, funciones de ventana, procedimientos almacenados, EXPLAIN) y MariaDB Foundation, *MariaDB Knowledge Base*.
