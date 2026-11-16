options(width = 160)
source("R/funciones.R"); df <- leer_datos("datos/default_credit_card_clients.csv")
K <- c(abr = 6, may = 5, jun = 4, jul = 3, ago = 2, sep = 1)
S <- sapply(K, function(k) df[[if (k == 1) "PAY_0" else paste0("PAY_", k)]])
B <- sapply(K, function(k) df[[paste0("BILL_AMT", k)]])
P <- sapply(K, function(k) df[[paste0("PAY_AMT", k)]])
PB <- cbind(P[, 2:6], NA); colnames(PB) <- names(K)          # pago del resumen de cada mes
pago <- function(m) { r <- PB[, m] / B[, m]
  ifelse(B[, m] <= 0, "sin_resumen", ifelse(PB[, m] == 0, "nada", ifelse(r >= 0.95, "total", "parcial"))) }
tope <- function(x) pmin(x, 3)
cat("1) Saltos: transiciones donde el atraso sube 2 o mas (atraso = max(codigo,0)), por tipo\n")
for (j in 2:6) { a <- tope(S[, j-1]); b <- tope(S[, j]); sal <- pmax(b,0) - pmax(a,0) >= 2
  cat(sprintf("%s->%s: saltos %4d | de <=0 a 2: %4d | de <=0 a 3+: %3d | otros: %3d\n", names(K)[j-1], names(K)[j], sum(sal), sum(sal & a <= 0 & b == 2), sum(sal & a <= 0 & b >= 3), sum(sal & a > 0))) }
cat("\n2) Codigo del mes m segun (codigo m-1, pago del resumen m). Meses may-ago (sep no tiene pago observado)\n")
for (a in c(0, 2)) { cat(sprintf("--- codigo previo %d ---\n", a))
  tt <- NULL
  for (j in 2:5) { m <- names(K)[j]; i <- tope(S[, j-1]) == a
    tt <- rbind(tt, data.frame(pago = pago(m)[i], cod = tope(S[i, j]))) }
  print(table(pago_del_resumen = tt$pago, codigo = tt$cod)) }
cat("\n3) Codigo 0 pero no pago nada del resumen (deberia ser atraso): monto del resumen\n")
for (m in names(K)[1:5]) { i <- S[, m] == 0 & B[, m] > 0 & PB[, m] == 0
  cat(sprintf("%s: n=%4d | resumen mediano %7.0f | resumen < 1%% del limite: %4.1f%% | codigo siguiente: %s\n", m, sum(i), median(B[i, m]), 100*mean(B[i,m] < 0.01*df$LIMIT_BAL[i]),
    paste(names(table(tope(S[i, match(m, names(K)) + 1]))), table(tope(S[i, match(m, names(K)) + 1])), sep=":", collapse=" "))) }
