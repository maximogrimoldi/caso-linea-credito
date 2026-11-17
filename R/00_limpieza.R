# 0. Limpieza del dataset y variable objetivo (propuesta A–D de CONTEXTO.md, sección 7).
#    Correr desde la carpeta del caso:  Rscript R/00_limpieza.R
#
#    Genera datos/base_limpia.csv: población limpia, 25 columnas originales (BILL_AMT1 bien
#    nombrada), malo, meses_atraso recalculada, variables construidas y muestra 70/30.
#
#    Alineación (auditoría, sección 6.1): el código del mes k describe cómo se pagó el resumen del
#    mes k durante el mes siguiente -> pago del resumen k = PAY_AMT_(k-1). Por eso saber si alguien
#    estaba al día en junio requiere el pago de julio: la decisión se toma a FIN DE JULIO.

source("R/funciones.R", encoding = "UTF-8")
df <- leer_datos("datos/default_credit_card_clients.csv")   # corrige el encabezado "t" -> BILL_AMT1
n0 <- nrow(df)

# ── Matrices cliente-mes (columnas: abr, may, jun, jul, ago, sep) ──────────────────────────────
K  <- c(abr = 6, may = 5, jun = 4, jul = 3, ago = 2, sep = 1)
S  <- sapply(K, function(k) df[[if (k == 1) "PAY_0" else paste0("PAY_", k)]])   # código de estado
B  <- sapply(K, function(k) df[[paste0("BILL_AMT", k)]])                         # resumen
P  <- sapply(K, function(k) df[[paste0("PAY_AMT", k)]])                          # pagado en el mes
PB <- cbind(P[, 2:6], sep = NA); colnames(PB) <- names(K)   # pago DEL resumen k (sep: no observado)

deuda    <- B > 0
cod_atr  <- S >= 1 & deuda                          # atraso por código, solo si había deuda
sin_pago <- deuda & PB == 0; sin_pago[is.na(sin_pago)] <- FALSE
atr_unif <- cod_atr | sin_pago                      # vara uniforme (la de julio–agosto)
R1 <- S >= 1 & !deuda                               # atraso sin deuda
R2 <- S >= 1 & deuda & PB >= 0.95 * B; R2[is.na(R2)] <- FALSE   # atraso habiendo pagado el total

# ── A. Datos contradictorios: se descarta al cliente ──────────────────────────────────────────
#    R1 en junio (su estado de junio, que define la población, no tiene sentido) y
#    R2 en cualquier mes de abril a agosto.
contradictorio <- R1[, "jun"] | rowSums(R2[, c("abr", "may", "jun", "jul", "ago")]) > 0

# ── B. Población: al día en junio (con la vara uniforme) ──────────────────────────────────────
#    Fuera: código >= 1 con deuda en junio, o figura al día pero no pagó nada de su resumen de junio.
#    Los atrasados en junio son cobranza, no "mantener la línea".
atrasado_jun <- atr_unif[, "jun"]
en_pob <- !contradictorio & !atrasado_jun

# ── C. Variable objetivo: atraso con deuda en julio, agosto o septiembre ──────────────────────
#    No se usa "default payment next month". Los "1" de septiembre sin resumen no cuentan
#    (no hay atraso sin deuda), pero el cliente no se descarta.
malo <- as.integer(rowSums(cod_atr[, c("jul", "ago", "sep")]) > 0)

# ── D. Historia de atrasos abril–mayo con la misma vara ───────────────────────────────────────
meses_atraso <- rowSums(atr_unif[, c("abr", "may")])

# No se toca (sección 7): saltos de 0 a 2 (son primeros atrasos), "1" de septiembre sin deuda,
# -2 con consumo, saldos negativos o sobre el límite, códigos raros de EDUCATION/MARRIAGE
# (no entran al modelo).

# ── Variables (solo información de abril a junio; nada de julio en adelante) ──────────────────
#    BILL_AMT3/PAY_AMT3 (julio) ya se conocen a fin de julio, pero se dejan afuera por prudencia,
#    igual que en el pipeline (decisión pendiente, CONTEXTO.md sección 7).
d <- df[en_pob, ]
U <- as.matrix(d[, c("BILL_AMT6", "BILL_AMT5", "BILL_AMT4")]) / d$LIMIT_BAL     # uso abr, may, jun
R <- as.matrix(d[, c("BILL_AMT6", "BILL_AMT5")])                                # resúmenes abr, may
prop <- as.matrix(d[, c("PAY_AMT5", "PAY_AMT4")]) / R                           # pagado may, jun
prop[R <= 0] <- NA                                                              # nada que pagar
prop[!is.na(prop) & prop > 1] <- 1
Sp <- S[en_pob, c("abr", "may", "jun")]
pago_prom <- rowMeans(prop, na.rm = TRUE); pago_prom[is.nan(pago_prom)] <- NA

vars <- data.frame(
  limite            = d$LIMIT_BAL,
  uso_jun           = U[, 3],
  uso_prom          = rowMeans(U),
  uso_max           = apply(U, 1, max),
  tend_uso          = U[, 3] - U[, 1],
  vol_uso           = apply(U, 1, sd),
  pago_jun          = prop[, 2],              # NA = no había resumen de mayo que pagar
  pago_prom         = pago_prom,              # NA = no hubo resumen ni en abril ni en mayo
  estado_jun        = Sp[, "jun"],            # -2 sin consumo, -1 pagó el total, 0 revolvente
  meses_atraso      = meses_atraso[en_pob],
  meses_revolvente  = rowSums(Sp == 0),
  meses_sin_consumo = rowSums(Sp == -2),
  saldo             = pmax(d$BILL_AMT4, 0))   # saldo / EAD (resumen de junio, mínimo 0)

# Separación entrenamiento/validación fija (misma semilla que el pipeline).
set.seed(2026)
idx <- sample(nrow(d), round(0.7 * nrow(d)))
muestra <- rep("validacion", nrow(d)); muestra[idx] <- "entrenamiento"

base_limpia <- cbind(d, malo = malo[en_pob], vars, muestra = muestra)

# ── Chequeos ──────────────────────────────────────────────────────────────────────────────────
pob <- which(en_pob)
stopifnot(
  nrow(base_limpia) == sum(en_pob),
  !any(R1[pob, "jun"]), !any(R2[pob, 1:5]),                 # A aplicado
  !any(atr_unif[pob, "jun"]), all(vars$estado_jun <= 0),    # B aplicado
  all(base_limpia$malo %in% 0:1),
  !any(duplicated(base_limpia$ID)))

cat(sprintf("Clientes originales:                          %6d\n", n0))
cat(sprintf("A. Descartados por datos contradictorios:      %6d  (atraso sin deuda en junio %d; atraso con pago total abr-ago %d)\n",
            sum(contradictorio), sum(R1[, "jun"]), sum(rowSums(R2[, 1:5]) > 0)))
cat(sprintf("B. Fuera por atrasados en junio:               %6d  (por código %d; al día pero sin pagar nada %d)\n",
            sum(!contradictorio & atrasado_jun), sum(!contradictorio & cod_atr[, "jun"]),
            sum(!contradictorio & !cod_atr[, "jun"] & sin_pago[, "jun"])))
cat(sprintf("Población final:                              %6d\n", nrow(base_limpia)))
cat(sprintf("C. Tasa de malo (jul-sep, con deuda):          %5.1f%%  | entrenamiento %.1f%% | validación %.1f%%\n",
            100 * mean(base_limpia$malo), 100 * mean(base_limpia$malo[muestra == "entrenamiento"]),
            100 * mean(base_limpia$malo[muestra == "validacion"])))
cat(sprintf("D. Con atraso en abr-may: %d clientes, mora %.1f%% (sin atraso: %.1f%%)\n",
            sum(vars$meses_atraso > 0), 100 * mean(base_limpia$malo[vars$meses_atraso > 0]),
            100 * mean(base_limpia$malo[vars$meses_atraso == 0])))
cat(sprintf("Muestra: entrenamiento %d | validación %d\n", sum(muestra == "entrenamiento"), sum(muestra == "validacion")))

write.csv(base_limpia, "datos/base_limpia.csv", row.names = FALSE)
cat("Escrito: datos/base_limpia.csv (", ncol(base_limpia), "columnas )\n")
