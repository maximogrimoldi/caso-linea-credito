# Caso "¿A quién le dejamos usar la línea de crédito?": documento de traspaso

Resume la consigna, todo lo que averiguamos de los datos, lo que está construido, los resultados y lo que falta decidir.
Está pensado para que alguien retome el trabajo sin releer la consigna ni el historial. Fecha: 16/11/2026.

**Leyenda:** ✅ = verificado con los datos · 🔶 = hipótesis o decisión pendiente · ❌ = idea descartada o corregida.

**Estado en una línea:** la limpieza A–D está aplicada (`R/00_limpieza.R` → `datos/base_limpia.csv`, 25.940 clientes,
14,9% de malos) y el pipeline corre de punta a punta sobre ella (`Rscript main.R`, ≈6,5 min por la validación cruzada de la
red), incluida la red neuronal (`R/07_red_neuronal.R`). El informe con la carilla para el Gerente está en
`informe/Informe_linea_de_credito.pdf`. Decidido: las variables de julio no entran. **Pendiente:** solo los
opcionales (sección 12).

---

## 0. Reglas de trabajo

- **En R base** (la consigna dice que alcanza; `nnet` solo si sobra tiempo). R 4.4.1 en `/usr/local/bin/R` (en Windows:
  `C:\Program Files\R\R-4.4.1\bin\Rscript.exe`).
- **Trabajo independiente** del TP de la barrera (`Riesgos/TP/`): no se importa nada de ahí.
- **No usar la variable objetivo tal como viene** (`default payment next month`): se arma una ventana propia.
- **Ser críticos:** decir qué no se sabe o no se pudo comprobar. "El AUC más alto, por sí solo, no gana nada."
- Código modular y sin partes innecesarias. Cada sección de la salida va de pregunta a resultado.

## 1. Archivos

| Ruta | Qué es |
|---|---|
| `material/Consigna_alumnos_caso_linea_de_credito_R.docx` | Consigna completa (resumida en la sección 2) |
| `material/Classic_scorecard.pdf` | Clase sobre el scorecard clásico (tramos, WoE, IV, logit, puntos, corte) |
| `material/3_default_credit_card_clients_uci.xls` | Datos originales UCI (Taiwán, 2005): 30.000 clientes × 25 columnas |
| `datos/default_credit_card_clients.csv` | El .xls convertido a CSV. ⚠️ **La columna `BILL_AMT1` viene con el encabezado `t`**; `leer_datos()` la corrige |
| `datos/base_limpia.csv` | Generada por `R/00_limpieza.R`: población limpia (25.940), columnas originales, `malo`, variables, `muestra` |
| `main.R` | Corre todo el pipeline (pasos 0 a 7) y guarda la salida |
| `R/funciones.R` | Todas las funciones (lectura, métricas, tramos/WoE/IV, scorecard, economía) |
| `R/00_limpieza.R` | Propuesta A–D (sección 7): genera las dos bases |
| `R/01_auditoria.R` … `R/07_red_neuronal.R` | Los siete pasos del análisis (sección 8) |
| `informe/informe.html` → `informe/Informe_linea_de_credito.pdf` | Carilla para el Gerente + informe técnico (PDF impreso con Edge headless) |
| `exploracion/inv1.R` … `inv5.R` | Investigación de consistencia de los datos (sección 6); no forman parte del pipeline |
| `resultados/salida.txt` | Salida completa del último corrido |
| `resultados/calibracion.png`, `resultados/resultado_por_corte.png`, `resultados/comp_*.png` | Gráficos (los `comp_` comparan logit, scorecard y red) |

## 2. La consigna, resumida

**Caso.** Una fintech tiene una línea de crédito dentro de su billetera (funciona como una tarjeta). No tiene modelo de
riesgo para ese producto. El Gerente de Riesgos pide: (1) un **scorecard** que estime la probabilidad de que un cliente
se **atrase 30 días o más**, y (2) una **recomendación** de a quién mantenerle la línea y a quién restringírsela.
Es un caso de clase en equipos de 2–3, en R, de unas 2 horas. **No hay solución correcta: se evalúa qué deciden y cómo
lo justifican.**

**Datos.** `LIMIT_BAL` (límite); `SEX`, `EDUCATION`, `MARRIAGE`, `AGE`; `PAY_0`, `PAY_2`…`PAY_6` (estado de pago de
septiembre a abril; **no existe `PAY_1`**); `BILL_AMT1`…`BILL_AMT6` (resumen, de septiembre a abril);
`PAY_AMT1`…`PAY_AMT6` (pagado durante el mes, de septiembre a abril); `default payment next month` (default de octubre).

| Mes | Estado | Resumen | Pagado durante el mes |
|---|---|---|---|
| Septiembre | `PAY_0` | `BILL_AMT1` | `PAY_AMT1` |
| Agosto | `PAY_2` | `BILL_AMT2` | `PAY_AMT2` |
| Julio | `PAY_3` | `BILL_AMT3` | `PAY_AMT3` |
| Junio | `PAY_4` | `BILL_AMT4` | `PAY_AMT4` |
| Mayo | `PAY_5` | `BILL_AMT5` | `PAY_AMT5` |
| Abril | `PAY_6` | `BILL_AMT6` | `PAY_AMT6` |

**Trampas que marca la consigna.**
- El pago de un mes cancela el resumen del mes anterior: proporción pagada = `PAY_AMT1 / BILL_AMT2`. ✅ El pago de
  septiembre coincide exacto con el resumen de agosto en el 13,6% de los clientes (con el de septiembre, solo 2,2%).
- Uso del límite = `BILL_AMT / LIMIT_BAL`. Hay saldos negativos y por encima del límite: no son errores.
- Los `PAY_` son códigos: −2 sin consumo, −1 pagó el total, 0 revolvente, 1…8 meses de atraso, 9 = 9 o más.
  **−2 y 0 no están documentados por la UCI.** "El atraso no puede saltar de a dos: donde pase, hay algo raro."

**Qué hay que resolver:** auditar los datos; definir población, momento de decisión y marca de mora (camino A: default
de octubre; **camino B, el nuestro: ventana propia**); construir variables; separar validación antes de mirar
resultados; dos modelos (logit con variables originales como referencia y scorecard clásico); evaluar (exactitud
contra el modelo que nunca predice mora, AUC/Gini/KS, calibración); decidir con los parámetros de negocio contra una
regla simple que haga de "sistema actual"; responsabilidad (¿usar `SEX`, `MARRIAGE`, `AGE`?, desempeño por grupo,
cómo explicarle la decisión a un cliente); comunicar.

**Entrega:** el script de R y **una página para el Gerente de Riesgos** (definición del problema, modelo, desempeño,
política recomendada con su resultado esperado, riesgos y límites).
**Se evalúa:** definición clara y sin información del futuro, validación honesta, tramos y variables con sentido de
negocio, decisión atada a costos, franqueza.

**Opcionales de la consigna:** red neuronal con `nnet`; scorecard por segmento; PSI y por qué importa medirlo en el
tiempo; sesgo de selección; variables a construir con la Central de Deudores del BCRA.

## 3. El scorecard clásico (método de la consigna)

1. **Tramos:** cuantiles y después juntar vecinos. Cada tramo con ≥ 5% de los clientes, con buenos y malos; tasa de mora
   monótona si la variable tiene orden; valores especiales en su propio tramo; **solo con entrenamiento**.
2. **WoE** = ln(% de buenos del tramo / % de malos del tramo), con porcentajes sobre el **total** de buenos y de malos.
   Positivo = menos riesgo. Si hay un conteo en cero, se suma 0,5.
3. **IV** = Σ (%buenos − %malos) × WoE. < 0,02 descartar; 0,02–0,10 débil; 0,10–0,30 medio; 0,30–0,50 fuerte;
   > 0,50 sospechoso (posible fuga de información).
4. **Logit sobre los WoE** explicando P(bueno). Los β deberían ser positivos y cercanos a 1. Selección: IV ≥ 0,02 de
   mayor a menor, descartando las variables con |correlación| > 0,7 con alguna ya incluida.
5. **Puntos:** 600 puntos = odds 50 a 1, PDO = 20 → Factor = 28,85, Offset = 487,12.
   `puntos = Factor × β × WoE + (Offset + Factor × β0) / n`. **Chequeo:** la suma de la tarjeta tiene que coincidir
   con Offset + Factor × predicción lineal.
6. **Uso:** PD = 1 / (1 + exp[(Puntaje − Offset) / Factor]). Con PD* = 25%, el corte es **519 puntos**.

## 4. Parámetros de negocio (consigna)

| Parámetro | Valor |
|---|---|
| Saldo / EAD | Resumen del mes de decisión, con mínimo 0 |
| Ingreso si paga | 20% del saldo en la ventana de 3 meses |
| Pérdida si incumple (LGD) | 60% del saldo |
| Restringido | Resultado 0 |

Mantener es rentable si (1 − PD) × 0,20 − PD × 0,60 > 0, es decir, si **PD < 25%**. Ese umbral no depende del saldo:
el saldo cambia cuánta plata está en juego, no el corte, siempre que las PD estén bien calibradas.

---

## 5. Hechos verificados de los datos ✅

- 30.000 filas, sin faltantes ni IDs duplicados. Default de octubre: 22,1%.
- `EDUCATION` tiene códigos 0, 5 y 6 sin documentar; `MARRIAGE` tiene 0 sin documentar. No entran al modelo.
- Saldos negativos: ≈2,2% de los cliente-mes. Saldos por encima del límite: del 2,7% (abril) al 7,0% (septiembre).

**Códigos de estado por mes:**

| Código | abr | may | jun | jul | ago | sep |
|---|---|---|---|---|---|---|
| −2 | 4.895 | 4.546 | 4.348 | 4.085 | 3.782 | 2.759 |
| −1 | 5.740 | 5.539 | 5.687 | 5.938 | 6.050 | 5.686 |
| 0 | 16.286 | 16.947 | 16.455 | 15.764 | 15.730 | 14.737 |
| **1** | **0** | **0** | **2** | **4** | **28** | **3.688** |
| 2 | 2.766 | 2.626 | 3.159 | 3.819 | 3.927 | 2.667 |
| 3 | 184 | 178 | 180 | 240 | 326 | 322 |
| 4–8 | 129 | 164 | 169 | 150 | 157 | 141 |

## 6. Investigación de consistencia de los datos (abril a septiembre) ✅

La pregunta fue qué datos tienen sentido y cuáles no, cruzando para cada cliente y cada mes el código, el resumen,
cuánto pagó de ese resumen y el código del mes anterior. Scripts de la investigación: `exploracion/inv1.R` … `inv5.R`
(exploratorios, fuera del pipeline; se corren desde la carpeta del caso con `Rscript exploracion/invN.R`):
inv1 = perfil de pago por código y consumo de los −2; inv2 = saltos y código según (código previo, pago); inv3 =
inventario R1/R2/R3; inv4 = vara de registro por mes y monto; inv5 = números de la propuesta A–D. Resultados:

### 6.1 A qué pago corresponde cada código (lo más importante)

**El código del mes k describe cómo se pagó el resumen del mes k, durante el mes siguiente** (pago = `PAY_AMT_(k−1)`,
resumen = `BILL_AMT_k`). Se comprobó probando las dos alineaciones posibles. Con esta, los perfiles son nítidos y
estables de abril a agosto. Porcentaje que pagó el total del resumen, entre los que tenían resumen > 0:

| Código | abr | may | jun | jul | ago |
|---|---|---|---|---|---|
| −2 | 93,5% | 93,4% | 93,8% | 94,3% | 92,8% |
| −1 | 97,8% | 98,2% | 98,9% | 98,9% | 98,1% |
| 0 | 1,2% | 0,9% | 0,8% | 0,8% | 0,8% |
| 2 | 0,3% | 0,3% | 0,5% | 0,4% | 0,3% |

El código 0 paga una parte en el 95–99% de los casos. El código 2 no paga nada (≈47%) o paga una parte (≈52%).

**Consecuencias:**
- **El estado de junio (`PAY_4`) se conoce recién con el pago de julio (`PAY_AMT3`).** La decisión no puede ser "a fin
  de junio" si usa el estado de junio.
- **El estado de septiembre depende del pago de octubre, que no está en los datos:** no se puede verificar con pagos.
- ❌ Un chequeo anterior comparaba el código de septiembre con el pago de septiembre. Era la alineación equivocada y
  sus conclusiones de detalle no valen (ver sección 11).

### 6.2 Los "saltos imposibles" no son errores: el primer atraso se anota como 2

Saltos (el atraso sube 2 o más de un mes al siguiente): 862 / 1.254 / 1.623 / 1.479 / 991 (abr→may … ago→sep).
**Todos son de "al día" (≤ 0) a 2.** Ninguno va de "al día" a 3 o más, y no hay otro tipo de salto.

- En este dataset el primer atraso se registra como 2, no como 1 (salvo en septiembre).
- **El número no cuenta meses.** Entre los que estaban en 2 y no pagaron nada del resumen siguiente, 2.274 siguen en 2
  y solo 640 pasan a 3. Funciona como categoría: ≤ 0 = al día, ≥ 2 = atrasado (3 o más = más grave).
- Con esa lectura, el código sigue al pago. Desde "0": no paga nada → 2 (3.193 casos); paga una parte → sigue en 0
  (56.734); paga todo → −1 (3.466). Desde "2": paga todo → −1 (775); paga una parte → sigue en 2 o vuelve a 0.
- ❌ **No se descartan:** borrar los saltos sería borrar casi todos los primeros atrasos, que es lo que se quiere predecir.

### 6.3 La vara para registrar atrasos cambia según el período

Clientes al día el mes anterior, con resumen > 0, que **no pagaron nada** de ese resumen. Porcentaje registrado como
atraso, por tamaño del resumen:

| Mes | ≤ 1.000 | 1.000–5.000 | 5.000–20.000 | > 20.000 |
|---|---|---|---|---|
| may | 13,8% | 10,8% | 45,1% | 80,5% |
| jun | 33,2% | 37,4% | 64,6% | 88,0% |
| jul | 95,7% | 100% | 100% | 99,1% |
| ago | 96,5% | 98,4% | 99,3% | 100% |

**Hay tres formas de registrar atrasos:**
- **abril–junio subregistra** (depende del monto);
- **julio–agosto registra siempre**;
- **septiembre** no se puede verificar y tiene "1" sin deuda (6.4).

Los no registrados son atrasos reales: los **512 clientes "al día" en junio que no pagaron nada** de su resumen tienen
**32,6% de mora posterior**, contra **18,6%** de los clientes en 0 que sí pagaron.

### 6.4 Inventario de inconsistencias (cliente-mes)

| Regla | abr | may | jun | jul | ago | sep |
|---|---|---|---|---|---|---|
| R1: código ≥ 1 sin deuda (resumen ≤ 0) | 22 | 52 | 96 | 125 | 84 | **1.689** |
| R2: código ≥ 1, pero pagó ≥ 95% del resumen | 8 | 8 | 15 | 15 | 11 | no se ve |
| R3: código 0/−1, resumen > 0 y pagó 0 | **557** | **893** | **512** | 12 | 10 | no se ve |

- **R1 en septiembre:** de los 1.833 "1" de septiembre que venían de −2/−1 en agosto, el **92,1% no tenía resumen de
  septiembre**. Esos atrasos son imposibles. Los "1" que venían de 2/3 (1.824) sí tienen deuda: son atrasados reales que
  bajaron de categoría. Quedan ≈145 "1" de septiembre con deuda que venían de −2/−1: **posibles primeros atrasos reales.**
- Clientes con alguna inconsistencia (abril a septiembre): R1 2.037, R2 57, R3 1.645 (de 30.000).
- El −2 ("sin consumo") no siempre significa eso: entre el 24% y el 52% de los −2 tienen consumo nuevo. No es un atraso,
  así que no afecta la marca de malo. Su significado no está documentado.

### 6.5 Qué variable sirve para depurar de forma consistente

**El pago del resumen de cada mes** (`PAY_AMT_(k−1)` contra `BILL_AMT_k`): existe de abril a agosto y en julio–agosto
confirma los códigos casi al 100%. Para septiembre solo se puede chequear si había deuda (`BILL_AMT1 > 0`).
Regla uniforme posible: **atraso en el mes k = resumen > 0 y (código ≥ 1 o no pagó nada de ese resumen).**

## 7. Propuesta de limpieza (✅ confirmada y aplicada en `R/00_limpieza.R`; las cifras se reproducen exactas)

**A. Descartar 153 clientes por datos contradictorios**
- 96 con código de atraso en junio sin tener deuda (R1 en junio): su estado de junio no tiene sentido.
- 57 con un código de atraso en un mes en que pagaron el total (R2, abril a agosto).

**B. Excluir de la población a los atrasados en junio** (decisión de diseño, no error de datos: es cobranza, no
"mantener la línea"):
- 3.384 por código (≥ 1 con deuda);
- **523 nuevos:** figuran al día pero no pagaron nada del resumen de junio (la vara de julio–agosto).
- **Población resultante: 25.940 clientes.**

**C. Variable dependiente: la regla definida.** `malo = 1` si tiene atraso (código ≥ 1) **con deuda** (resumen > 0) en
algún mes de julio, agosto o septiembre. Tasa: 14,9%. Agregar "o no pagó nada" en julio–agosto cambia solo 24 clientes,
así que la regla queda como está.

**D. Meses con atraso en abril–mayo, con la misma vara** (código ≥ 1 con deuda, o no pagó nada del resumen). Los
clientes con atraso previo pasan de 1.637 a 2.657. Los 1.020 que se agregan tienen 21,7% de mora, contra 12,7% de los
que no tienen ninguno: la variable gana información.

**No se toca:** los saltos de 0 a 2 (son los primeros atrasos); los "1" de septiembre sin deuda (no se descarta al
cliente, solo no se cuenta ese código como atraso; descartarlos sesgaría la muestra hacia los clientes activos); el −2
con consumo; los saldos negativos o sobre el límite; los códigos raros de `EDUCATION`/`MARRIAGE`.

**Implicancia sobre el momento de decisión:** usar el pago de julio para saber si estaba al día en junio mueve la
decisión a **fin de julio**. Lo conocido entonces: estados de abril a junio, resúmenes de abril a julio y pagos de abril
a julio. La madurez (estados de julio a septiembre) se conoce con los pagos de agosto a octubre, así que sigue siendo
futuro. ✅ Decidido: `BILL_AMT3`/`PAY_AMT3` **no** se suman como variables y el saldo/EAD sigue siendo `BILL_AMT4`
(resumen de junio). Se declara en los límites.

**CSV a generar:** `datos/base_limpia.csv` con los 25.940 clientes, las 25 columnas originales (con `BILL_AMT1` bien
nombrada), `malo` (1/0) y `meses_atraso` recalculada.

---

## 8. Pipeline construido (sobre la base limpia)

Correr desde la carpeta del caso: `Rscript main.R` (≈6,5 min; casi todo es la CV de la red). Escribe
`resultados/salida.txt` y los gráficos.

| Módulo | Qué hace |
|---|---|
| `R/funciones.R` | `leer_datos` (corrige el encabezado `t`), métricas (AUC, KS, calibración con IC 95%, PSI), tramos (`armar_cortes`: deciles → junta tramos chicos o sin buenos/malos → fuerza monotonía; NA = tramo "Especial"), `woe_tabla`, `ajustar_scorecard` (IV, selección, logit sobre WoE, saca β negativos, tarjeta), `puntuar`, economía (`resultado_realizado`, `resultado_esperado`, `corte_optimo`, `ic_diferencia` por bootstrap) |
| `00_limpieza.R` | Propuesta A–D; genera `base_limpia.csv` con la partición 70/30 (semilla 2026). En `main.R` corre en su propio entorno |
| `01_auditoria.R` | Sobre los datos ORIGINALES: códigos por mes, transiciones, saltos, alineación código-pago, atrasos sin deuda, montos |
| `02_ventana.R` | Lee `base_limpia.csv`: población, `malo` (verifica con `stopifnot` que es ≥ 1 con deuda en jul–sep), variantes de la marca para la sensibilidad, variables, train/test según la columna `muestra` |
| `03_modelos.R` | Logit de referencia y scorecard con su tarjeta y el chequeo de suma. Tramos, WoE e IV solo con entrenamiento |
| `04_evaluacion.R` | Exactitud, AUC/Gini/KS, calibración, PSI, tarjetas alternativas, sensibilidad a la marca de malo |
| `05_decision.R` | Políticas en plata, IC bootstrap contra el sistema actual, curva de resultado por corte, sensibilidad a ingreso/LGD, motivos por cliente |
| `06_responsabilidad.R` | Desempeño por sexo, edad y estado civil; aporte de las variables sensibles |
| `07_red_neuronal.R` | Red `nnet` (mismas variables candidatas, estandarizadas con entrenamiento; tamaño y decay por CV de 5 pliegues en entrenamiento; promedio de 5 inicios) y comparación de los tres modelos: AUC, calibración, plata contra el sistema actual, explicabilidad |

**Definición usada:** población = al día en junio después de A y B (25.940: código −2 4.327, −1 5.658, 0 15.955);
`malo` = código ≥ 1 con deuda en julio–septiembre (14,9%; 15,2% en entrenamiento, 14,3% en validación);
entrenamiento 18.158 / validación 7.782. Decisión a fin de julio, con variables solo de abril a junio.

**Variables candidatas** (solo abril–junio): `limite`, `uso_jun`, `uso_prom`, `uso_max`, `tend_uso`, `vol_uso`,
`pago_jun` (`PAY_AMT4/BILL_AMT5`), `pago_prom` (mayo–junio), `estado_jun` (categórica −2/−1/0), `meses_atraso`
(abril–mayo, **con la vara de pagos, regla D**), `meses_revolvente`, `meses_sin_consumo`. Proporción pagada: NA si no
había resumen (tramo "Especial"; en la red, 0 + indicador), tope en 1.

**Logit de referencia:** `LIMIT_BAL`, `PAY_4`–`PAY_6`, `BILL_AMT4`–`BILL_AMT6`, `PAY_AMT4`–`PAY_AMT6`, tal como vienen.

## 9. Resultados (validación, base limpia)

**Scorecard elegido:** `limite` (IV 0,29), `uso_jun` (0,24), `estado_jun` (0,23), `pago_jun` (0,21), `meses_atraso` (0,19),
`tend_uso` (0,05). `vol_uso` salió por β negativo. Los β van de 0,03 (`pago_jun`, casi nulo) a 0,85, todos positivos.
El chequeo de la tarjeta da una diferencia de 1e-13 puntos. Corte de equilibrio: 518,8 puntos (PD 25%).

| Validación | Logit de referencia | Scorecard | Red neuronal (8 neuronas, decay 1) |
|---|---|---|---|
| AUC entrenamiento → validación | 0,697 → 0,692 | 0,708 → 0,708 | 0,723 → 0,713 |
| Gini / KS | 0,384 / 0,279 | 0,415 / 0,310 | 0,427 / 0,314 |
| Brier | 0,1144 | 0,1128 | 0,1124 |
| Deciles de calibración dentro del IC 95% | 7 de 10 | **10 de 10** | 8 de 10 |
| PD media (mora observada 14,3%) | 15,0% | 15,0% | 15,0% |
| Explicabilidad | 11 coeficientes sobre montos/códigos crudos | Tarjeta de 31 casilleros, motivo por cliente | 137 pesos, caja negra |

- Diferencias de AUC (IC 95% bootstrap): scorecard − logit +0,015 [+0,007; +0,023]; red − scorecard +0,006 [+0,000; +0,012].
- Exactitud con corte 50%: "nunca predice mora" 85,7%, logit 85,7%, scorecard 85,8%: no informa nada.
- PSI entrenamiento contra validación: 0,001 (trivial: partición al azar del mismo período).
- Tarjeta de 3 variables (límite, estado de junio, atraso): AUC 0,703. Tarjeta sin límite: AUC 0,688.
- Sensibilidad a la marca: ≥ 1 con deuda 14,3% (AUC 0,708; IV `estado_jun` 0,227); ≥ 1 literal 19,9% (0,672; 0,016);
  ≥ 2 13,9% (0,719; 0,322). Con la marca literal, los sin consumo serían los más riesgosos (25,2% contra 4,9%).

**Políticas (validación, resultado realizado en millones de NT$):**

| Política | Restringidos | Mora de los mantenidos | Resultado | Diferencia contra el sistema actual (IC 90%) |
|---|---|---|---|---|
| Mantener a todos | 0% | 14,3% | 26,7 | −2,47 [−3,55; −1,48] |
| **Sistema actual** (restringir si se atrasó en abril–mayo, regla D) | 9,8% | 12,1% | **29,2** | — |
| Logit de referencia, PD < 25% | 9,2% | 12,1% | 28,6 | −0,62 [−1,44; +0,07] |
| **Scorecard, puntaje ≥ 519** | 12,7% | 11,3% | **29,5** | +0,29 [−0,16; +0,73] |
| Scorecard, corte óptimo de entrenamiento (521) | 14,5% | 11,0% | 29,5 | +0,29 [−0,20; +0,78] |
| Scorecard sin límite, ≥ 519 | 8,4% | 12,1% | 28,9 | −0,26 [−0,68; +0,17] |
| Red neuronal, PD < 25% | 14,9% | 11,0% | 29,2 | +0,04 [−0,56; +0,60] |

- Red − scorecard: −0,26 MM [−0,75; +0,22]; deciden distinto en 385 clientes (4,9%).
- Resultado esperado según el scorecard (29,0 MM) contra realizado (29,5): las PD sirven para decidir.
- **Sensibilidad a los parámetros:** con ingreso 10% y LGD 80%, sistema actual −7,0 MM contra scorecard +1,6 MM; con
  margen alto (30%), la regla casi alcanza.
- **Motivos de los restringidos:** límite 64%, atraso previo 36%.
- **Responsabilidad:** menores de 30: 17,9% de restringidos contra 9,6% en 30–44, con mora real de 15,9% contra 13,7%;
  límite mediano 100.000 contra 200.000. Sumar sexo, edad y estado civil no mejora el AUC (0,708 → 0,706): no se usan.

*Referencia, antes de la limpieza (población `PAY_4 ≤ 0`, 26.490 clientes, `meses_atraso` por código):* AUC del
scorecard 0,698, del logit 0,688; scorecard +0,29 MM [−0,07; +0,65] contra el sistema actual. Las conclusiones no cambian.

## 10. Conclusiones (con la propuesta A–D aplicada)

1. **La marca de la consigna (≥ 1 literal) no sirve con estos datos:** cuenta como atrasos los "1" de septiembre sin
   deuda. Se usa "≥ 1 con deuda".
2. **Los datos tienen tres formas de registrar atrasos** (abril–junio laxa, julio–agosto estricta, septiembre ambigua).
   La regla D corrige la historia de abril–mayo; el sistema actual medido así es más exigente (restringe 9,8%) y más fuerte.
3. **El scorecard ordena de forma aceptable (AUC 0,708) y es el único calibrado en los 10 deciles,** pero en plata
   **casi no le gana a la regla simple** (+0,29 MM, IC que incluye el cero).
4. **La ventaja viene del límite.** Sin él, el scorecard pierde contra la regla. El límite es una decisión previa del
   banco, está correlacionado con la edad y es el motivo principal de 2 de cada 3 restricciones.
5. **Un AUC más alto no implica una mejor decisión:** la red tiene el AUC más alto (0,713) pero gana menos que el
   scorecard (29,2 contra 29,5 MM) y no se puede explicar. El logit de referencia pierde 0,62 MM contra la regla.
6. **Recomendación:** scorecard con corte en 519 puntos. El grueso del valor está en restringir a quien ya se atrasó; el
   scorecard suma si el negocio acepta usar el límite como variable y conviene validarlo en otro período antes.

**Límites a declarar:** no hay validación fuera del período; la exposición usa el saldo y no la línea disponible (un
cliente con saldo 0 puede usar todo su límite); solo se observan clientes aprobados (sesgo de selección); el
significado de los códigos se infirió de los datos y no está documentado; los "1" de septiembre con deuda (≈145) son
ambiguos; no se usan las variables de julio aunque se conocen al decidir (decisión conservadora contra fugas de
información, que puede costar algo de discriminación).

## 11. Registro de correcciones (para no repetir errores)

- ❌ **"El 1 de septiembre no es atraso porque esos clientes pagaron en septiembre":** usaba la alineación equivocada
  (código de septiembre contra pago de septiembre). Con la correcta, el pago relevante es el de octubre, que no está.
  El argumento válido es otro: el 92% de esos "1" no tenía resumen de septiembre (no hay atraso sin deuda).
- ❌ **Marca "≥ 2" como principal:** se eligió con aquel argumento. Se reemplazó por "≥ 1 con deuda", que respeta los 30
  días de la consigna y solo descarta atrasos imposibles. Coincide con "≥ 2" en el 99,4% de los clientes.
- ❌ **"Decisión a fin de junio":** el estado de junio se conoce con el pago de julio. Hoy el modelo no usa nada de
  julio (no hubo fuga), pero la descripción era incorrecta. Con la propuesta B, la decisión pasa a fin de julio.
- ❌ **"Los saltos de 0 a 2 son datos imposibles a descartar":** son la forma en que este dataset anota el primer atraso.
- ❌ **Lectura vieja de la sección de datos** ("el 1 de septiembre sí parece un pago salteado"; "el pago de julio no
  confirma un atraso oculto"): ambas usaban la alineación equivocada. Reemplazadas por la sección 6.

## 12. Pendientes

1. ✅ **Propuesta A–D aplicada** (`R/00_limpieza.R` → `datos/base_limpia.csv`). Cifras
   idénticas a la sección 7: 153 + 3.907 fuera, 25.940 clientes, 14,9% de malos, 2.657 con atraso previo.
2. ✅ **`02_ventana.R` lee la base limpia** y `main.R` corre de punta a punta (pasos 0 a 7), con la red neuronal dentro
   del pipeline (`R/07_red_neuronal.R`). Las conclusiones de la sección 10 se mantienen.
   ✅ Cerrado: las variables de julio (`BILL_AMT3`, `PAY_AMT3`) **no** entran y la EAD sigue siendo el saldo de junio.
   El modelo queda como está (solo abril–junio); figura en los límites del informe y de la sección 10.
3. ✅ **Informe y carilla para el Gerente:** `informe/Informe_linea_de_credito.pdf` (página 1: carilla para el Gerente;
   páginas 2–6: problema, datos, limpieza, comparación de modelos, política recomendada y límites). Fuente:
   `informe/informe.html`. Para regenerarlo después de cambiar resultados: editar el HTML con los números nuevos y
   ejecutar `msedge --headless=new --no-pdf-header-footer --print-to-pdf=informe/Informe_linea_de_credito.pdf informe/informe.html`.
4. Opcionales: validación fuera de tiempo con ventanas corridas (por ejemplo, entrenar en abril–mayo → junio–julio y
   validar en mayo–junio → julio–agosto, ambas antes de septiembre; con la vara uniforme de 6.5); ✅ `nnet` como
   comparación (hecho); scorecard por tramo de límite.
