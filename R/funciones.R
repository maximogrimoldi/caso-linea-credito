# Funciones del pipeline. R base, sin paquetes.

# ── Lectura ─────────────────────────────────────────────────────────────────────
leer_datos <- function(ruta) {
  df <- read.csv(ruta, check.names = FALSE)
  names(df)[names(df) == "t"] <- "BILL_AMT1"   # encabezado roto en el CSV convertido
  names(df)[names(df) == "default payment next month"] <- "default_oct"
  df
}

# ── Salida ──────────────────────────────────────────────────────────────────────
seccion <- function(titulo, pregunta = NULL) {
  cat("\n", strrep("=", 90), "\n", titulo, "\n", sep = "")
  if (!is.null(pregunta)) cat("Pregunta: ", pregunta, "\n", sep = "")
  cat(strrep("=", 90), "\n", sep = "")
}
sub_seccion <- function(t) cat("\n--- ", t, " ---\n", sep = "")
pct <- function(x, d = 1) setNames(sprintf(paste0("%.", d, "f%%"), 100 * x), names(x))
millones <- function(x) round(x / 1e6, 1)

# ── Métricas (score: mayor = más riesgo; y: 1 = malo) ──────────────────────────
auc <- function(score, y) {
  r <- rank(score); n1 <- sum(y == 1); n0 <- sum(y == 0)
  (sum(r[y == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}
ks <- function(score, y) {
  s <- sort(unique(score))
  max(abs(ecdf(score[y == 1])(s) - ecdf(score[y == 0])(s)))
}
discriminacion <- function(score, y) {
  a <- auc(score, y)
  round(c(AUC = a, Gini = 2 * a - 1, KS = ks(score, y)), 3)
}

# Calibración por grupos de igual tamaño ordenados por PD, con IC 95% de la tasa observada.
calibracion <- function(pd, y, n = 10) {
  g <- cut(rank(pd, ties.method = "first"), n, labels = FALSE)
  pd_m <- tapply(pd, g, mean); obs <- tapply(y, g, mean); k <- tabulate(g, n)
  ee <- sqrt(pd_m * (1 - pd_m) / k)
  data.frame(grupo = 1:n, n = k, pd_media = round(pd_m, 3), tasa_obs = round(obs, 3),
             dentro_ic95 = abs(obs - pd_m) <= 1.96 * ee)
}

# PSI entre dos distribuciones de puntaje, con tramos fijados en la muestra de referencia a.
psi <- function(a, b, n = 10) {
  cortes <- unique(quantile(a, seq(0, 1, length.out = n + 1), names = FALSE))
  cortes[c(1, length(cortes))] <- c(-Inf, Inf)
  k <- length(cortes) - 1
  pa <- pmax(tabulate(cut(a, cortes), k) / length(a), 1e-4)
  pb <- pmax(tabulate(cut(b, cortes), k) / length(b), 1e-4)
  sum((pb - pa) * log(pb / pa))
}

# ── Tramos, WoE e IV ───────────────────────────────────────────────────────────
# Arranca con deciles (o con cada valor si hay pocos) y junta vecinos hasta que cada tramo
# tenga >= min_pct de los clientes, buenos y malos, y tasa de mora monótona. NA = tramo especial.
armar_cortes <- function(x, y, monotona = TRUE, min_pct = 0.05, n_ini = 10) {
  ok <- !is.na(x); xv <- x[ok]; yv <- y[ok]; n_min <- min_pct * length(x)
  u <- sort(unique(xv))
  cortes <- if (length(u) <= n_ini) (head(u, -1) + tail(u, -1)) / 2 else
    unique(quantile(xv, seq(0, 1, length.out = n_ini + 1)[2:n_ini], names = FALSE))
  signo <- sign(cor(xv, yv, method = "spearman"))
  repeat {
    k <- length(cortes) + 1
    if (k == 1) break
    g <- findInterval(xv, cortes, left.open = TRUE) + 1          # tramos (a, b]
    n <- tabulate(g, k); m <- tabulate(g[yv == 1], k); t <- m / n
    chicos <- which(n < n_min | m == 0 | m == n)
    if (length(chicos)) {                                         # juntar con el vecino más parecido
      i <- chicos[which.min(n[chicos])]
      izq <- i == k || (i > 1 && isTRUE(abs(t[i - 1] - t[i]) <= abs(t[i + 1] - t[i])))
      cortes <- cortes[-(if (izq) i - 1 else i)]
      next
    }
    v <- if (monotona) which(signo * diff(t) < 0) else integer(0)
    if (length(v)) { cortes <- cortes[-v[which.min(abs(diff(t))[v])]]; next }
    break
  }
  cortes
}

# cortes = NULL indica variable categórica: cada valor es un tramo.
aplicar_tramos <- function(x, cortes) {
  if (is.null(cortes)) {
    niveles <- as.character(sort(unique(x[!is.na(x)])))
    tramo <- as.character(x)
  } else {
    niveles <- levels(cut(0, c(-Inf, cortes, Inf), dig.lab = 3))
    tramo <- niveles[findInterval(x, cortes, left.open = TRUE) + 1]
  }
  factor(ifelse(is.na(x), "Especial", tramo), levels = c(niveles, "Especial"))
}

woe_tabla <- function(tramo, y) {
  tramo <- droplevels(tramo)
  n <- as.vector(table(tramo))
  m <- as.vector(tapply(y == 1, tramo, sum)); b <- n - m
  tasa <- m / n
  if (any(m == 0 | b == 0)) { m <- m + 0.5; b <- b + 0.5 }       # evita log(0)
  pb <- b / sum(b); pm <- m / sum(m); woe <- log(pb / pm)
  data.frame(tramo = levels(tramo), n = n, pct_clientes = round(n / sum(n), 3),
             tasa_mora = round(tasa, 3), woe = woe, iv = (pb - pm) * woe)
}

# ── Scorecard ──────────────────────────────────────────────────────────────────
FACTOR <- 20 / log(2)                    # PDO = 20
OFFSET <- 600 - FACTOR * log(50)         # 600 puntos = odds 50 a 1
pd_desde_puntaje <- function(s) 1 / (1 + exp((s - OFFSET) / FACTOR))
puntaje_desde_pd <- function(pd) OFFSET + FACTOR * log((1 - pd) / pd)

woe_columna <- function(x, cortes, tabla) {
  w <- tabla$woe[match(as.character(aplicar_tramos(x, cortes)), tabla$tramo)]
  ifelse(is.na(w), 0, w)                 # tramo no visto en entrenamiento = riesgo promedio
}

ajustar_scorecard <- function(d, vars, malo, categoricas = character(0), iv_min = 0.02, cor_max = 0.7) {
  y <- d[[malo]]
  cortes <- setNames(lapply(vars, function(v)
    if (v %in% categoricas) NULL else armar_cortes(d[[v]], y)), vars)
  tablas <- setNames(lapply(vars, function(v) woe_tabla(aplicar_tramos(d[[v]], cortes[[v]]), y)), vars)
  iv <- sapply(tablas, function(t) sum(t$iv))
  W <- sapply(vars, function(v) woe_columna(d[[v]], cortes[[v]], tablas[[v]]))

  # Selección: IV >= iv_min de mayor a menor, sin |cor| > cor_max con una ya elegida.
  sel <- character(0)
  for (v in names(sort(iv[iv >= iv_min], decreasing = TRUE)))
    if (!length(sel) || all(abs(cor(W[, v], W[, sel])) <= cor_max)) sel <- c(sel, v)
  # Logit sobre WoE explicando P(bueno); se sacan variables con beta negativo (redundancia).
  sin_signo <- character(0)
  repeat {
    mod <- glm(bueno ~ ., data = data.frame(bueno = 1 - y, W[, sel, drop = FALSE]), family = binomial)
    b <- coef(mod)[-1]
    if (all(b > 0)) break
    sin_signo <- c(sin_signo, names(which.min(b))); sel <- setdiff(sel, sin_signo)
  }
  b0 <- coef(mod)[1]; const <- (OFFSET + FACTOR * b0) / length(sel)
  tarjeta <- do.call(rbind, lapply(sel, function(v) {
    t <- tablas[[v]]
    data.frame(variable = v, t[, c("tramo", "n", "tasa_mora")], woe = round(t$woe, 3),
               puntos = round(FACTOR * b[[v]] * t$woe + const, 1))
  }))
  list(cortes = cortes, tablas = tablas, iv = sort(iv, decreasing = TRUE), sel = sel,
       sin_signo = sin_signo, modelo = mod, const = const, tarjeta = tarjeta)
}

# Puntos por variable (matriz), puntaje total y PD. Usa los puntos sin redondear.
puntuar <- function(sc, d) {
  b <- coef(sc$modelo)
  P <- sapply(sc$sel, function(v)
    FACTOR * b[[v]] * woe_columna(d[[v]], sc$cortes[[v]], sc$tablas[[v]]) + sc$const)
  P <- matrix(P, ncol = length(sc$sel), dimnames = list(NULL, sc$sel))
  list(puntos = P, puntaje = rowSums(P), pd = pd_desde_puntaje(rowSums(P)))
}

# ── Economía (parámetros de la consigna) ───────────────────────────────────────
pd_equilibrio <- function(ingreso, lgd) ingreso / (ingreso + lgd)
# Resultado con lo que efectivamente pasó (validación): ingreso si es bueno, pérdida si es malo.
resultado_realizado <- function(mantener, saldo, malo, ingreso = 0.20, lgd = 0.60)
  sum(mantener * saldo * ifelse(malo == 1, -lgd, ingreso))
resultado_esperado <- function(mantener, pd, saldo, ingreso = 0.20, lgd = 0.60)
  sum(mantener * saldo * ((1 - pd) * ingreso - pd * lgd))

# IC 90% bootstrap de la diferencia de resultado realizado entre dos políticas (remuestreando clientes).
ic_diferencia <- function(a, b, saldo, malo, B = 2000, ingreso = 0.20, lgd = 0.60) {
  v <- saldo * ifelse(malo == 1, -lgd, ingreso) * (a - b)
  set.seed(1)
  quantile(replicate(B, sum(sample(v, replace = TRUE))), c(0.05, 0.95), names = FALSE)
}

# Corte de puntaje que maximiza el resultado realizado (mantener si puntaje >= corte).
corte_optimo <- function(puntaje, saldo, malo, ingreso = 0.20, lgd = 0.60) {
  o <- order(-puntaje); s <- puntaje[o]
  acum <- cumsum((saldo * ifelse(malo == 1, -lgd, ingreso))[o])
  ultimo <- c(s[-1] != s[-length(s)], TRUE)                   # cortar solo entre puntajes distintos
  cand <- data.frame(corte = s[ultimo], resultado = acum[ultimo])
  cand <- rbind(data.frame(corte = Inf, resultado = 0), cand) # opción: restringir a todos
  cand[which.max(cand$resultado), ]
}
