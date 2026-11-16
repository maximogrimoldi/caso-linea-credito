# 2. Definición del problema: población, punto de observación, marca de mora y variables.
#    El código de un mes describe cómo se pagó el resumen de ese mes, durante el mes siguiente
#    (auditoría). La decisión se toma cuando se conoce el estado de junio, es decir en julio,
#    usando estados de abril a junio y resúmenes y pagos hasta junio. Madurez: estados de julio a
#    septiembre (se conocen con los pagos de agosto a octubre).

seccion("2. DEFINICIÓN DEL PROBLEMA",
        "¿A quién evaluamos, con qué información y qué cuenta como 'malo'?")

# Marca de mora: atraso (código >= 1) en algún estado de julio a septiembre, contando solo los
# meses con resumen que pagar: no hay atraso sin deuda. Descarta los '1' imposibles de septiembre.
fut <- as.matrix(df[, c("PAY_3", "PAY_2", "PAY_0")])                 # estados jul, ago, sep
res <- as.matrix(df[, c("BILL_AMT3", "BILL_AMT2", "BILL_AMT1")])     # resúmenes jul, ago, sep
df$malo_dep <- as.integer(rowSums(fut >= 1 & res > 0) > 0)           # principal
df$malo_1   <- as.integer(rowSums(fut >= 1) > 0)                     # literal de la consigna
df$malo_2   <- as.integer(rowSums(fut >= 2) > 0)                     # solo códigos 2 o más
DEFINICIONES <- c(malo_dep = ">= 1 con deuda en jul-sep (principal)",
                  malo_1 = ">= 1 en jul-sep (literal de la consigna)", malo_2 = ">= 2 en jul-sep")

# Población: al día en junio. Los atrasados en junio son un caso de cobranza, no de mantener la línea.
en_pob <- df$PAY_4 <= 0
cat(sprintf("Atrasados en junio (fuera de la población): %d clientes (%s); mora posterior: %s.\n",
            sum(!en_pob), pct(mean(!en_pob)), pct(mean(df$malo_dep[!en_pob]))))

# Variables: estados de abril a junio, resúmenes y pagos hasta junio. Prohibido: estados de julio
# en adelante (PAY_3/PAY_2/PAY_0), resúmenes y pagos de julio en adelante y el default de octubre.
# PAY_AMT3 (pago de julio) ya se conoce al decidir, pero se deja afuera por prudencia.
construir_variables <- function(d) {
  U <- as.matrix(d[, c("BILL_AMT6", "BILL_AMT5", "BILL_AMT4")]) / d$LIMIT_BAL      # uso abr, may, jun
  # Proporción pagada: el pago de un mes cancela el resumen del mes anterior.
  R <- as.matrix(d[, c("BILL_AMT6", "BILL_AMT5")])                                 # resúmenes abr, may
  prop <- as.matrix(d[, c("PAY_AMT5", "PAY_AMT4")]) / R                            # pagado may, jun
  prop[R <= 0] <- NA                                                               # nada que pagar
  prop[!is.na(prop) & prop > 1] <- 1                                               # pagó todo o más
  S <- as.matrix(d[, c("PAY_6", "PAY_5", "PAY_4")])                                # estado abr, may, jun
  pago_prom <- rowMeans(prop, na.rm = TRUE)
  data.frame(
    limite            = d$LIMIT_BAL,
    uso_jun           = U[, 3],
    uso_prom          = rowMeans(U),
    uso_max           = apply(U, 1, max),
    tend_uso          = U[, 3] - U[, 1],
    vol_uso           = apply(U, 1, sd),
    pago_jun          = prop[, 2],
    pago_prom         = ifelse(is.nan(pago_prom), NA, pago_prom),
    estado_jun        = S[, 3],
    meses_atraso      = rowSums(S[, 1:2] >= 1),
    meses_revolvente  = rowSums(S == 0),
    meses_sin_consumo = rowSums(S == -2))
}
DESCRIPCION <- c(
  limite = "Límite de la línea", uso_jun = "Uso del límite en junio",
  uso_prom = "Uso promedio abr-jun", uso_max = "Uso máximo abr-jun",
  tend_uso = "Cambio del uso abr->jun", vol_uso = "Volatilidad del uso",
  pago_jun = "Proporción pagada en junio", pago_prom = "Proporción pagada promedio may-jun",
  estado_jun = "Estado de pago en junio", meses_atraso = "Meses con atraso abr-may",
  meses_revolvente = "Meses en revolvente", meses_sin_consumo = "Meses sin consumo")
VARS <- names(DESCRIPCION)

ORIGINALES <- c("LIMIT_BAL", "PAY_4", "PAY_5", "PAY_6", "BILL_AMT4", "BILL_AMT5", "BILL_AMT6",
                "PAY_AMT4", "PAY_AMT5", "PAY_AMT6")
pob <- cbind(df[en_pob, c("ID", "SEX", "MARRIAGE", "AGE", ORIGINALES, names(DEFINICIONES))],
             construir_variables(df[en_pob, ]))
pob$malo  <- pob$malo_dep
pob$saldo <- pmax(pob$BILL_AMT4, 0)                                  # saldo / EAD a fin de junio

# Separar validación ANTES de mirar cualquier relación con la mora.
set.seed(2026)
idx   <- sample(nrow(pob), round(0.7 * nrow(pob)))
train <- pob[idx, ]
test  <- pob[-idx, ]
cat(sprintf("Población: %d clientes -> entrenamiento %d | validación %d (70/30, semilla 2026).\n",
            nrow(pob), nrow(train), nrow(test)))

sub_seccion("Tasa de mora según la definición (entrenamiento)")
print(data.frame(definicion = DEFINICIONES,
                 tasa = pct(colMeans(train[, names(DEFINICIONES)])), row.names = NULL))

sub_seccion("Tasa de mora por estado de junio, según la definición (entrenamiento)")
print(sapply(names(DEFINICIONES), function(m) pct(tapply(train[[m]], train$estado_jun, mean))))
cat("(-2 = sin consumo, -1 = pagó el total, 0 = revolvente)\n")
