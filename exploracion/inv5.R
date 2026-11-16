source("R/funciones.R"); df <- leer_datos("datos/default_credit_card_clients.csv")
K <- c(abr = 6, may = 5, jun = 4, jul = 3, ago = 2, sep = 1)
S <- sapply(K, function(k) df[[if (k == 1) "PAY_0" else paste0("PAY_", k)]])
B <- sapply(K, function(k) df[[paste0("BILL_AMT", k)]])
P <- sapply(K, function(k) df[[paste0("PAY_AMT", k)]])
PB <- cbind(P[, 2:6], NA); colnames(PB) <- names(K)
deuda <- B > 0
cod_atr <- S >= 1 & deuda                                   # atraso por codigo, con deuda
sin_pago <- deuda & PB == 0; sin_pago[is.na(sin_pago)] <- FALSE
atr_unif <- cod_atr | sin_pago                              # atraso con la vara de jul-ago
R1 <- S >= 1 & !deuda; R2 <- S >= 1 & deuda & PB >= 0.95 * B; R2[is.na(R2)] <- FALSE
n <- nrow(df)
inc_jun <- R1[, "jun"]                                      # estado de junio contradictorio (atraso sin deuda)
r2_any <- rowSums(R2[, 1:5]) > 0
atr_jun <- atr_unif[, "jun"]
cat("Total:", n, "\n")
cat("A descartar por dato contradictorio: atraso sin deuda en junio:", sum(inc_jun), "| atraso con pago total (abr-ago):", sum(r2_any), "| union:", sum(inc_jun | r2_any), "\n")
quedan <- !(inc_jun | r2_any)
cat("Atrasados en junio (fuera de poblacion): por codigo", sum(quedan & cod_atr[, "jun"]), "| solo por no pagar nada", sum(quedan & !cod_atr[, "jun"] & sin_pago[, "jun"]), "\n")
pob <- quedan & !atr_jun
cat("Poblacion final:", sum(pob), "\n")
malo_cod <- rowSums(cod_atr[, c("jul","ago","sep")]) > 0
malo_uni <- rowSums(atr_unif[, c("jul","ago","sep")]) > 0
cat("Tasa malo regla anterior (>=1 con deuda):", round(mean(malo_cod[pob]), 4), " | con vara uniforme:", round(mean(malo_uni[pob]), 4), " | difieren:", sum(malo_cod[pob] != malo_uni[pob]), "\n")
ma_cod <- rowSums(S[, c("abr","may")] >= 1); ma_uni <- rowSums(atr_unif[, c("abr","may")])
cat("meses_atraso abr-may cambia en", sum(ma_cod[pob] != ma_uni[pob]), "clientes de la poblacion; con atraso: codigo", sum(ma_cod[pob] > 0), "-> uniforme", sum(ma_uni[pob] > 0), "\n")
cat("Tasa malo segun atraso abr-may uniforme (0/1+):", round(tapply(malo_cod[pob], ma_uni[pob] > 0, mean), 3), "\n")
cat("  solo detectados por no pago (no por codigo):", round(mean(malo_cod[pob & ma_cod == 0 & ma_uni > 0]), 3), " n=", sum(pob & ma_cod == 0 & ma_uni > 0), "\n")
