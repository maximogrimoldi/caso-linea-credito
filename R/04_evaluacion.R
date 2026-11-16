# 4. Evaluación en validación: exactitud contra el modelo ingenuo, discriminación, calibración,
#    estabilidad y sensibilidad a la definición de malo.

seccion("4. EVALUACIÓN", "¿Ordena bien, sus probabilidades son creíbles y cuánto depende de la definición?")

p_te <- puntuar(sc, test)
train$pd_logit <- predict(logit, train, type = "response")
test$pd_logit  <- predict(logit, test, type = "response")
train$puntaje  <- p_tr$puntaje; train$pd_sc <- p_tr$pd
test$puntaje   <- p_te$puntaje; test$pd_sc  <- p_te$pd

sub_seccion("Exactitud (validación, corte en PD = 50%)")
print(c(nunca_predice_mora = pct(1 - mean(test$malo)),
        logit = pct(mean((test$pd_logit > 0.5) == test$malo)),
        scorecard = pct(mean((test$pd_sc > 0.5) == test$malo))))

sub_seccion("Discriminación")
print(rbind(logit_train     = discriminacion(train$pd_logit, train$malo),
            logit_valid     = discriminacion(test$pd_logit, test$malo),
            scorecard_train = discriminacion(train$pd_sc, train$malo),
            scorecard_valid = discriminacion(test$pd_sc, test$malo)))

sub_seccion("Calibración en validación por deciles de PD")
cal <- list(logit = calibracion(test$pd_logit, test$malo), scorecard = calibracion(test$pd_sc, test$malo))
print(cbind(cal$scorecard, logit = cal$logit[, c("pd_media", "tasa_obs", "dentro_ic95")]))
cat(sprintf("PD media vs. tasa observada: scorecard %s vs %s | logit %s vs %s\n",
            pct(mean(test$pd_sc)), pct(mean(test$malo)), pct(mean(test$pd_logit)), pct(mean(test$malo))))

png("resultados/calibracion.png", width = 900, height = 450, res = 110)
par(mfrow = c(1, 2), mar = c(4, 4, 2, 1))
for (m in names(cal)) {
  plot(cal[[m]]$pd_media, cal[[m]]$tasa_obs, xlim = c(0, 0.7), ylim = c(0, 0.7), pch = 19,
       xlab = "PD predicha", ylab = "Tasa de mora observada", main = paste(m, "(validación)"))
  abline(0, 1, lty = 2); abline(v = 0.25, col = "grey60")
}
dev.off()

sub_seccion("Estabilidad del puntaje (PSI entrenamiento vs. validación)")
cat(sprintf("PSI = %.4f\n", psi(train$puntaje, test$puntaje)))

sub_seccion("¿Qué variables sostienen la discriminación? Tarjetas alternativas (AUC en validación)")
sc_3       <- ajustar_scorecard(train, c("limite", "estado_jun", "meses_atraso"), "malo", categoricas = "estado_jun")
sc_sin_lim <- ajustar_scorecard(train, setdiff(VARS, "limite"), "malo", categoricas = "estado_jun")
print(round(c(completa = auc(test$pd_sc, test$malo),
              limite_estado_atraso = auc(puntuar(sc_3, test)$pd, test$malo),
              sin_limite = auc(puntuar(sc_sin_lim, test)$pd, test$malo)), 3))

sub_seccion("Sensibilidad a la definición de malo (cada scorecard se reentrena con su propia marca)")
sens <- t(sapply(names(DEFINICIONES), function(m) {
  s <- ajustar_scorecard(train, VARS, m, categoricas = "estado_jun")
  c(tasa_valid = pct(mean(test[[m]])),
    AUC_propio = round(auc(puntuar(s, test)$pd, test[[m]]), 3),
    AUC_scorecard_principal = round(auc(test$pd_sc, test[[m]]), 3),
    IV_estado_jun = round(s$iv[["estado_jun"]], 3),
    variables = paste(s$sel, collapse = ", "))
}))
print(sens, quote = FALSE)
