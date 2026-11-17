# 7. Red neuronal (opcional de la consigna) y comparación de los tres modelos: logit de referencia,
#    scorecard clásico y red. Usa train/test, pd_logit, pd_sc, puntaje, CORTE, PD_EQ y politicas de
#    los pasos 2 a 5. Mismas muestras y misma economía para los tres.

seccion("7. RED NEURONAL Y COMPARACIÓN DE MODELOS",
        "¿Una red neuronal decide mejor que el logit y el scorecard? ¿Qué se gana y qué se pierde?")
library(nnet)

# Entradas de la red: las mismas variables candidatas del scorecard, numéricas y sin NA.
# Proporción pagada NA (no había resumen) -> 0 + indicador; estado_jun -> dummies (base: revolvente).
# Se estandariza con media y desvío de ENTRENAMIENTO.
matriz_red <- function(d) cbind(
  as.matrix(d[, c("limite", "uso_jun", "uso_prom", "uso_max", "tend_uso", "vol_uso",
                  "meses_atraso", "meses_revolvente", "meses_sin_consumo")]),
  pago_jun = ifelse(is.na(d$pago_jun), 0, d$pago_jun), pago_prom = ifelse(is.na(d$pago_prom), 0, d$pago_prom),
  sin_resumen_may = is.na(d$pago_jun), sin_resumen_abr_may = is.na(d$pago_prom),
  jun_sin_consumo = d$estado_jun == -2, jun_pago_total = d$estado_jun == -1)
Mtr <- matriz_red(train); mu <- colMeans(Mtr); de <- apply(Mtr, 2, sd)
Xtr <- scale(Mtr, mu, de); Xte <- scale(matriz_red(test), mu, de)

ajustar_red <- function(X, y, size, decay, semillas = 1:5)
  lapply(semillas, function(s) { set.seed(s)
    nnet(X, y, size = size, decay = decay, entropy = TRUE, maxit = 500, trace = FALSE, MaxNWts = 5000) })
predecir_red <- function(redes, X) rowMeans(sapply(redes, function(r) predict(r, X)))   # promedio de inicios

sub_seccion("7.1 Elección de neuronas y penalización (CV de 5 pliegues dentro de entrenamiento, AUC)")
set.seed(2026); pliegue <- sample(rep(1:5, length.out = nrow(train)))
grilla_red <- expand.grid(size = c(2, 4, 8), decay = c(0.01, 0.1, 1))
grilla_red$auc_cv <- round(apply(grilla_red, 1, function(g) mean(sapply(1:5, function(k) {
  en <- pliegue != k
  auc(predecir_red(ajustar_red(Xtr[en, ], train$malo[en], g[["size"]], g[["decay"]], semillas = 1), Xtr[!en, ]),
      train$malo[!en]) }))), 4)
print(grilla_red[order(-grilla_red$auc_cv), ], row.names = FALSE)
mej <- grilla_red[which.max(grilla_red$auc_cv), ]
cat(sprintf("Elegida: %d neuronas, decay %.2f (%d pesos). Predicción = promedio de 5 redes con distinto inicio.\n",
            mej$size, mej$decay, (ncol(Xtr) + 1) * mej$size + mej$size + 1))
red <- ajustar_red(Xtr, train$malo, mej$size, mej$decay)
train$pd_red <- predecir_red(red, Xtr)
test$pd_red  <- predecir_red(red, Xte)

# ── Comparación en validación ──────────────────────────────────────────────────────────────────
MODELOS <- c(logit = "pd_logit", scorecard = "pd_sc", red = "pd_red")
sub_seccion("7.2 Discriminación y calibración (validación)")
cal3 <- lapply(MODELOS, function(m) calibracion(test[[m]], test$malo))
comp <- t(sapply(names(MODELOS), function(nm) { m <- MODELOS[[nm]]
  c(AUC_train = round(auc(train[[m]], train$malo), 3), AUC_valid = round(auc(test[[m]], test$malo), 3),
    Gini = round(2 * auc(test[[m]], test$malo) - 1, 3), KS = round(ks(test[[m]], test$malo), 3),
    Brier = round(mean((test[[m]] - test$malo)^2), 4),
    PD_media = round(mean(test[[m]]), 3), Tasa_obs = round(mean(test$malo), 3),
    Deciles_en_IC95 = sum(cal3[[nm]]$dentro_ic95)) }))
print(comp)
set.seed(1)
boot_auc <- replicate(1000, { i <- sample(nrow(test), replace = TRUE)
  sapply(MODELOS, function(m) auc(test[[m]][i], test$malo[i])) })
for (par_m in list(c("red", "scorecard"), c("red", "logit"), c("scorecard", "logit"))) {
  d <- boot_auc[par_m[1], ] - boot_auc[par_m[2], ]
  cat(sprintf("AUC %s − %s: %+.4f, IC 95%% [%+.4f; %+.4f]\n", par_m[1], par_m[2],
              auc(test[[MODELOS[par_m[1]]]], test$malo) - auc(test[[MODELOS[par_m[2]]]], test$malo),
              quantile(d, 0.025), quantile(d, 0.975)))
}
print(round(cor(test[, MODELOS]), 3))

sub_seccion("7.3 Decisión en plata (validación; mantener si PD < 25%, que equivale a puntaje >= corte)")
pol3 <- list("Sistema actual (atraso en abr-may)" = politicas[[2]],
             "Logit: PD < 25%" = test$pd_logit < PD_EQ,
             "Scorecard: puntaje >= corte 25%" = test$puntaje >= CORTE,
             "Red neuronal: PD < 25%" = test$pd_red < PD_EQ)
tab3 <- t(sapply(pol3, function(m) {
  d <- resultado_realizado(m, test$saldo, test$malo) - resultado_realizado(pol3[[1]], test$saldo, test$malo)
  ic <- ic_diferencia(m, pol3[[1]], test$saldo, test$malo)
  c(resumen_politica(m), dif_vs_actual = round(d / 1e6, 2), ic90_inf = round(ic[1] / 1e6, 2), ic90_sup = round(ic[2] / 1e6, 2))
}))
print(tab3, quote = FALSE)
ic_rs <- ic_diferencia(pol3[[4]], pol3[[3]], test$saldo, test$malo)
cat(sprintf("Red − scorecard: %+.2f MM, IC 90%% [%+.2f; %+.2f] | decisiones distintas: %d clientes (%s)\n",
            (resultado_realizado(pol3[[4]], test$saldo, test$malo) - resultado_realizado(pol3[[3]], test$saldo, test$malo)) / 1e6,
            ic_rs[1] / 1e6, ic_rs[2] / 1e6, sum(pol3[[4]] != pol3[[3]]), pct(mean(pol3[[4]] != pol3[[3]]))))

sub_seccion("7.4 Explicabilidad")
print(data.frame(
  modelo = c("Logit de referencia", "Scorecard", "Red neuronal"),
  parametros = c(length(coef(logit)), nrow(sc$tarjeta), (ncol(Xtr) + 1) * mej$size + mej$size + 1),
  como_se_explica = c("Coeficientes sobre columnas crudas; signos y escalas difíciles de leer (montos, códigos)",
                      "Tarjeta de puntos por tramo; motivo de restricción = variable con más puntos perdidos",
                      "Pesos sin interpretación directa; harían falta métodos aproximados (caja negra)")),
  row.names = FALSE)

# ── Gráficos ───────────────────────────────────────────────────────────────────────────────────
COL3 <- c(logit = "#7A7A7A", scorecard = "#2E5A88", red = "#C8553D"); LTY3 <- c(3, 1, 2)
roc <- function(p, y) { o <- order(-p); cbind(c(0, cumsum(y[o] == 0) / sum(y == 0)), c(0, cumsum(y[o] == 1) / sum(y == 1))) }
png("resultados/comp_roc.png", 1400, 1300, res = 220); par(mar = c(4.5, 4.5, 1, 1))
plot(NA, xlim = c(0, 1), ylim = c(0, 1), asp = 1, xlab = "Buenos marcados como malos", ylab = "Malos detectados")
for (nm in names(MODELOS)) lines(roc(test[[MODELOS[nm]]], test$malo), col = COL3[nm], lty = LTY3[names(MODELOS) == nm], lwd = 2)
abline(0, 1, col = "grey80")
legend("bottomright", bty = "n", lwd = 2, col = COL3, lty = LTY3,
       legend = sprintf("%s (AUC %.3f)", c("Logit de referencia", "Scorecard", "Red neuronal"), comp[, "AUC_valid"]))
dev.off()

png("resultados/comp_calibracion.png", 1400, 1300, res = 220); par(mar = c(4.5, 4.5, 1, 1))
plot(NA, xlim = c(0, 0.45), ylim = c(0, 0.45), asp = 1, xlab = "PD media del decil", ylab = "Mora observada")
for (nm in names(MODELOS)) points(cal3[[nm]]$pd_media, cal3[[nm]]$tasa_obs, pch = c(15, 19, 17)[names(MODELOS) == nm], col = COL3[nm])
abline(0, 1, col = "grey60", lty = 3); abline(v = PD_EQ, col = "grey40", lty = 2)
legend("topleft", bty = "n", pch = c(15, 19, 17), col = COL3, legend = c("Logit de referencia", "Scorecard", "Red neuronal"))
dev.off()

umbr <- seq(0.05, 0.6, by = 0.01)
curv <- sapply(umbr, function(u) sapply(MODELOS, function(m) millones(resultado_realizado(test[[m]] < u, test$saldo, test$malo))))
png("resultados/comp_umbral.png", 1600, 1000, res = 220); par(mar = c(4.5, 4.5, 1, 1))
matplot(umbr * 100, t(curv), type = "l", lty = LTY3, lwd = 2, col = COL3,
        xlab = "Umbral de PD para mantener la línea (%)", ylab = "Resultado realizado (MM NT$)")
abline(h = millones(resultado_realizado(pol3[[1]], test$saldo, test$malo)), col = "black", lty = 4)
abline(v = PD_EQ * 100, col = "grey40", lty = 2)
legend("bottomright", bty = "n", lwd = 2, lty = c(LTY3, 4), col = c(COL3, "black"),
       legend = c("Logit de referencia", "Scorecard", "Red neuronal", "Sistema actual"))
dev.off()
