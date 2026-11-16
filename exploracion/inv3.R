options(width = 160)
source("R/funciones.R"); df <- leer_datos("datos/default_credit_card_clients.csv")
K <- c(abr = 6, may = 5, jun = 4, jul = 3, ago = 2, sep = 1)
S <- sapply(K, function(k) df[[if (k == 1) "PAY_0" else paste0("PAY_", k)]])
B <- sapply(K, function(k) df[[paste0("BILL_AMT", k)]])
P <- sapply(K, function(k) df[[paste0("PAY_AMT", k)]])
PB <- cbind(P[, 2:6], NA); colnames(PB) <- names(K)
R1 <- S >= 1 & B <= 0                                  # atraso sin deuda
R2 <- S >= 1 & B > 0 & PB >= 0.95 * B                  # atraso pero pago el total de ese resumen
R3 <- S <= 0 & S != -2 & B > 0 & PB == 0               # al dia (0/-1) pero no pago nada
cat("Casos por mes (cliente-mes):\n")
print(rbind(R1_atraso_sin_deuda = colSums(R1), R2_atraso_pago_total = colSums(R2, na.rm = TRUE), R3_aldia_sin_pago = colSums(R3, na.rm = TRUE)))
malo <- as.integer(rowSums(S[, 4:6] >= 1 & B[, 4:6] > 0) > 0)
pob <- S[, "jun"] <= 0
cat("\nTasa de malo (>=1 con deuda, jul-sep) en la poblacion:", round(mean(malo[pob]), 3), "\n")
for (r in c("R2", "R3")) { M <- get(r)
  i <- pob & M[, "jun"] %in% TRUE; cat(sprintf("%s en junio dentro de la poblacion: n=%d, tasa malo %.3f\n", r, sum(i), mean(malo[i]))) }
i0 <- pob & S[, "jun"] == 0 & !(R3[, "jun"] %in% TRUE); cat(sprintf("Referencia: codigo 0 en junio que si pago: tasa malo %.3f\n", mean(malo[i0])))
cat("\nR3 en junio: pago del mes siguiente (julio) y codigo de julio\n"); i <- pob & R3[, "jun"] %in% TRUE
print(summary(PB[i, "jul"] / B[i, "jul"])); print(table(julio = pmin(S[i, "jul"], 3)))
# R2 en meses objetivo: afectan la marca?
cat("\nClientes de la poblacion cuya marca depende de un codigo R2 (atraso con pago total) en jul-ago:\n")
solo_r2 <- pob & malo == 1 & rowSums((S[, 4:6] >= 1 & B[, 4:6] > 0) & !(R2[, 4:6] %in% TRUE)) == 0
cat(sum(solo_r2), "\n")
cat("\nClientes con alguna inconsistencia abr-sep: R1", sum(rowSums(R1) > 0), " R2", sum(rowSums(R2, na.rm=TRUE) > 0), " R3", sum(rowSums(R3, na.rm=TRUE) > 0), " de", nrow(df), "\n")
