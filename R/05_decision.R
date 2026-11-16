# 5. Decisión: a quién mantenerle la línea, con plata y no con una métrica. Todo se evalúa en
#    validación con lo que efectivamente pasó; el único parámetro que se elige con entrenamiento
#    es el corte "óptimo".

seccion("5. DECISIÓN", "¿A quién le mantenemos la línea y cuánto mejora frente al sistema actual?")

PD_EQ <- pd_equilibrio(0.20, 0.60)
CORTE <- puntaje_desde_pd(PD_EQ)
opt   <- corte_optimo(train$puntaje, train$saldo, train$malo)
cat(sprintf("Equilibrio: PD = %s -> corte = %.1f puntos | corte que maximiza el resultado en entrenamiento: %.1f puntos (PD %s)\n",
            pct(PD_EQ), CORTE, opt$corte, pct(pd_desde_puntaje(opt$corte))))

politicas <- list(
  "Mantener a todos"                    = rep(TRUE, nrow(test)),
  "Sistema actual (atraso en abr-may)"  = test$meses_atraso == 0,
  "Logit: PD < 25%"                     = test$pd_logit < PD_EQ,
  "Scorecard: puntaje >= corte 25%"     = test$puntaje >= CORTE,
  "Scorecard: corte óptimo de train"    = test$puntaje >= opt$corte,
  "Scorecard sin límite: corte 25%"     = puntuar(sc_sin_lim, test)$puntaje >= CORTE)

resumen_politica <- function(mantener, d = test, ingreso = 0.20, lgd = 0.60) c(
  restringidos     = pct(mean(!mantener)),
  saldo_restring   = pct(sum(d$saldo[!mantener]) / sum(d$saldo)),
  mora_mantenidos  = pct(mean(d$malo[mantener])),
  mora_restring    = if (any(!mantener)) pct(mean(d$malo[!mantener])) else "-",
  resultado_MM     = millones(resultado_realizado(mantener, d$saldo, d$malo, ingreso, lgd)))

sub_seccion("Políticas en validación (resultado realizado, millones de NT$)")
tab <- t(sapply(politicas, resumen_politica))
print(tab, quote = FALSE)
cat(sprintf("Resultado esperado según el scorecard para su política: %.1f MM (realizado: %s MM)\n",
            millones(resultado_esperado(politicas[[4]], test$pd_sc, test$saldo)), tab[4, "resultado_MM"]))

sub_seccion("Diferencia contra el sistema actual, con IC 90% bootstrap (millones de NT$)")
print(t(sapply(politicas[-2], function(m) {
  d <- resultado_realizado(m, test$saldo, test$malo) - resultado_realizado(politicas[[2]], test$saldo, test$malo)
  ic <- ic_diferencia(m, politicas[[2]], test$saldo, test$malo)
  round(c(diferencia = d, ic90_inf = ic[1], ic90_sup = ic[2]) / 1e6, 2)
})))
r <- !politicas[[4]]
cat(sprintf("Restringidos por el scorecard que el sistema actual mantiene: %d (mora %s)\n",
            sum(r & politicas[[2]]), pct(mean(test$malo[r & politicas[[2]]]))))

# Curva de resultado según el corte, para ver qué tan plano es el óptimo.
cortes <- seq(480, 600, by = 2)
curva <- sapply(cortes, function(k) c(
  train = resultado_realizado(train$puntaje >= k, train$saldo, train$malo) / nrow(train),
  test  = resultado_realizado(test$puntaje >= k, test$saldo, test$malo) / nrow(test)))
png("resultados/resultado_por_corte.png", width = 800, height = 450, res = 110)
matplot(cortes, t(curva), type = "l", lty = 1, lwd = 2, col = c("grey50", "black"),
        xlab = "Corte (mantener si puntaje >= corte)", ylab = "Resultado por cliente (NT$)",
        main = "Resultado realizado según el corte")
abline(v = CORTE, lty = 2); legend("bottomright", c("entrenamiento", "validación"),
                                   col = c("grey50", "black"), lwd = 2, bty = "n")
dev.off()

sub_seccion("Sensibilidad a los parámetros de negocio (validación, millones de NT$)")
grilla <- expand.grid(ingreso = c(0.10, 0.20, 0.30), lgd = c(0.40, 0.60, 0.80))
sensib <- t(apply(grilla, 1, function(g) {
  pd_eq <- pd_equilibrio(g[["ingreso"]], g[["lgd"]])
  k <- puntaje_desde_pd(pd_eq)
  rr <- function(m) millones(resultado_realizado(m, test$saldo, test$malo, g[["ingreso"]], g[["lgd"]]))
  c(g, PD_eq = round(pd_eq, 3), corte = round(k), restring = round(mean(test$puntaje < k), 3),
    todos = rr(politicas[[1]]), actual = rr(politicas[[2]]), scorecard = rr(test$puntaje >= k))
}))
print(sensib)

sub_seccion("Motivos por cliente: puntos perdidos frente al mejor tramo de cada variable")
mejor   <- tapply(sc$tarjeta$puntos, sc$tarjeta$variable, max)[sc$sel]
perdida <- sweep(-p_te$puntos, 2, mejor, "+")[r, , drop = FALSE]
motivo1 <- sc$sel[apply(perdida, 1, which.max)]
print(sort(round(prop.table(table(DESCRIPCION[motivo1])), 3), decreasing = TRUE))
ej <- which(r)[1]
cat(sprintf("\nEjemplo, cliente %d (puntaje %.0f, PD %s):\n", test$ID[ej], test$puntaje[ej], pct(test$pd_sc[ej])))
top <- head(sort(perdida[1, ], decreasing = TRUE), 2)
for (v in names(top)) cat(sprintf("  %s: -%.0f puntos frente al mejor tramo\n", DESCRIPCION[[v]], top[[v]]))
