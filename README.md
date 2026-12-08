# Portafolio Profesional — Cálculo Actuarial

**Alejandro Emiliano Gaytán Jaramillo** · Actuaría y Ciencia de Datos, UMSNH
**Enfoque:** gestión y medición de **riesgos financieros** (crédito y mercado).

Tres proyectos individuales que cubren el ciclo completo de un analista de riesgos: **dónde viven los datos** (bases de datos), **cuánto puedo perder en el mercado** (VaR/ES) y **quién probablemente no pagará** (scoring de crédito). Los tres comparten un hilo conductor: la pérdida esperada $EL = PD \times LGD \times EAD$ y el riesgo de mercado de un mismo portafolio.

## Proyectos

| # | Proyecto | Pregunta que responde | Herramientas | Carpeta |
|---|---|---|---|---|
| 1 | **Sistema de Gestión de Riesgos Financieros** | ¿Cómo almaceno y mido el riesgo de una cartera de crédito y de portafolios de inversión? (pérdida esperada, etapas IFRS 9, VaR) | SQL · MariaDB | [`1-riesgos-financieros-sql`](1-riesgos-financieros-sql/) |
| 2 | **VaR y Expected Shortfall con backtesting** | ¿Cuánto puede perder un portafolio en un día y qué tan confiable es el modelo? (4 métodos, Kupiec, Christoffersen, Basilea) | R | [`2-var-es-portafolio-r`](2-var-es-portafolio-r/) |
| 3 | **Scoring de crédito (PD)** | ¿Qué probabilidad tiene un solicitante de incumplir? (regresión logística, AUC, scorecard, calificaciones) | R | [`3-scoring-credito-pd-r`](3-scoring-credito-pd-r/) |

## Cómo se conectan

```
Proyecto 3: PD estimada por modelo ──┐
                                      ├──► Pérdida esperada (PD x LGD x EAD) ──► Proyecto 1 (SQL)
Proyecto 2: VaR con covarianzas ──────┘     y riesgo de mercado del mismo portafolio
```

- El Proyecto 2 **resuelve una limitación del Proyecto 1** (VaR como suma de VaR individuales) y usa el mismo portafolio.
- El Proyecto 3 **estima con un modelo** las PD que el Proyecto 1 tenía como tabla fija, y usa la misma escala de calificaciones (AA a CCC).

## Organización del repositorio

Este repositorio contiene **tres proyectos independientes, cada uno en su carpeta**. Cada carpeta es **autocontenida**: se puede revisar y ejecutar sin necesitar las demás.

```
portafolio-actuarial/
├── README.md                          ← este archivo
├── 1-riesgos-financieros-sql/
│   ├── README.md                      ← resumen, requisitos, pasos de ejecución
│   ├── docs/documento_teorico.md      ← porqué, para qué y cómo
│   ├── sql/                           ← producto principal
│   └── data/                          ← datos
├── 2-var-es-portafolio-r/
│   ├── README.md
│   ├── docs/documento_teorico.md
│   ├── R/                             ← producto principal
│   └── data/
└── 3-scoring-credito-pd-r/
    ├── README.md
    ├── docs/documento_teorico.md
    ├── R/                             ← producto principal
    └── data/
```

## Cómo revisar cada proyecto

Entra a la carpeta del proyecto y sigue su `README.md`:

| Proyecto | Comando | Requiere |
|---|---|---|
| 1 | `./run_all.sh` | MariaDB 10.x o MySQL 8 (o Google Colab, sin instalar nada) |
| 2 | `Rscript run_all.R` | R ≥ 4.0 (sin paquetes extra) |
| 3 | `Rscript run_all.R` | R ≥ 4.0 (sin paquetes extra) |

Todos usan **rutas relativas** y traen sus datos incluidos. Los datos son **simulados** y así se declara en cada documento; el código está preparado para usar datos reales (instrucciones en cada README).

## Contacto

📧 alejandrogaytan734@gmail.com
