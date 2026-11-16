source("R/funciones.R"); df <- leer_datos("datos/default_credit_card_clients.csv")
K <- c(abr = 6, may = 5, jun = 4, jul = 3, ago = 2, sep = 1)
S <- sapply(K, function(k) df[[if (k == 1) "PAY_0" else paste0("PAY_", k)]])
B <- sapply(K, function(k) df[[paste0("BILL_AMT", k)]])
P <- sapply(K, function(k) df[[paste0("PAY_AMT", k)]])
PB <- cbind(P[, 2:6], NA); colnames(PB) <- names(K)
cat("Clientes al dia el mes anterior (0/-1), con resumen > 0 este mes y que NO pagaron nada de ese resumen:\n")
cat("% registrado como atraso (>=1), por tamaño del resumen\n")
tam <- function(x) cut(x, c(0, 1000, 5000, 20000, Inf), c("<=1k", "1k-5k", "5k-20k", ">20k"))
for (j in 2:5) { m <- names(K)[j]; i <- S[, j-1] %in% c(-1, 0) & B[, m] > 0 & PB[, m] == 0
  x <- tapply(S[i, m] >= 1, tam(B[i, m]), mean); n <- table(tam(B[i, m]))
  cat(sprintf("%s: n=%4d | ", m, sum(i)), paste(sprintf("%s %5.1f%% (n=%d)", names(x), 100*x, n), collapse=" | "), "\n") }
cat("\nAbril (sin mes previo): al dia, resumen>0, no pago nada:", sum(S[,1] %in% c(-1,0) & B[,1] > 0 & PB[,1] == 0), "\n")
