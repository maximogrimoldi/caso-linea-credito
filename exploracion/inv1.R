options(width = 160)
source("R/funciones.R"); df <- leer_datos("datos/default_credit_card_clients.csv")
K <- c(abr = 6, may = 5, jun = 4, jul = 3, ago = 2, sep = 1)
S <- sapply(K, function(k) df[[if (k == 1) "PAY_0" else paste0("PAY_", k)]])
B <- sapply(K, function(k) df[[paste0("BILL_AMT", k)]])
P <- sapply(K, function(k) df[[paste0("PAY_AMT", k)]])          # pagado DURANTE ese mes
# pago del resumen del mes m = pago del mes siguiente (columna m+1); sep no tiene
PB <- cbind(P[, 2:6], NA); colnames(PB) <- names(K)
cat("1) Perfil de pago del resumen de cada mes, por codigo (solo resumen > 0). nada / parcial / total(>=95%)\n")
for (m in names(K)[1:5]) {
  cat(m, ": ")
  for (c in c(-2, -1, 0, 2, 3)) { i <- S[, m] == c & B[, m] > 0; if (sum(i) < 30) next
    r <- PB[i, m] / B[i, m]
    cat(sprintf("[c%2d n=%5d nada %4.1f parc %4.1f tot %4.1f] ", c, sum(i), 100*mean(PB[i, m] == 0), 100*mean(PB[i,m] > 0 & r < .95), 100*mean(r >= .95))) }
  cat("\n") }
cat("\n2) Codigo -2: % con resumen > 0 y consumo nuevo (resumen - (resumen anterior - pago del mes)) > 0\n")
for (j in 2:6) { m <- names(K)[j]; i <- S[, m] == -2
  cons <- B[, m] - (B[, j-1] - P[, m])
  cat(sprintf("%s: n=%d | resumen>0: %4.1f%% | consumo nuevo > 1000: %4.1f%% | resumen == anterior (sin movimiento): %4.1f%%\n", m, sum(i), 100*mean(B[i,m] > 0), 100*mean(cons[i] > 1000), 100*mean(B[i,m] == B[i,j-1]))) }
cat("\n3) Codigo 0 (revolvente): % que pago el resumen ANTERIOR? (el codigo 0 en m implica algo sobre m?)\n")
