# 6. Responsabilidad: SEX, MARRIAGE y AGE no entran al modelo. Se revisa cómo se comporta el
#    scorecard por grupo y cuánto se ganaría (o no) usándolas.

seccion("6. RESPONSABILIDAD", "¿El modelo trata parecido a los grupos? ¿Hace falta usar datos sensibles?")

grupos <- list(
  sexo  = factor(test$SEX, 1:2, c("hombre", "mujer")),
  edad  = cut(test$AGE, c(0, 29, 44, Inf), c("<30", "30-44", "45+")),
  civil = factor(ifelse(test$MARRIAGE %in% 1:2, test$MARRIAGE, 3), 1:3, c("casado", "soltero", "otro")))
por_grupo <- do.call(rbind, lapply(names(grupos), function(g) {
  do.call(rbind, lapply(levels(grupos[[g]]), function(k) {
    i <- grupos[[g]] == k
    data.frame(variable = g, grupo = k, n = sum(i), mora_obs = round(mean(test$malo[i]), 3),
               pd_media = round(mean(test$pd_sc[i]), 3), AUC = round(auc(test$pd_sc[i], test$malo[i]), 3),
               restringidos = round(mean(test$puntaje[i] < CORTE), 3), limite_mediano = median(test$limite[i]))
  }))
}))
print(por_grupo, row.names = FALSE)

sub_seccion("¿Cuánto aportarían los datos sensibles? (logit sobre el puntaje, AUC en validación)")
socio <- function(d) data.frame(malo = d$malo, puntaje = d$puntaje, sexo = factor(d$SEX),
                                edad = cut(d$AGE, c(0, 29, 44, Inf)),
                                civil = factor(ifelse(d$MARRIAGE %in% 1:2, d$MARRIAGE, 3)))
con_socio <- glm(malo ~ ., data = socio(train), family = binomial)
cat(sprintf("AUC scorecard: %.3f | scorecard + sexo, edad y estado civil: %.3f\n",
            auc(test$pd_sc, test$malo), auc(predict(con_socio, socio(test)), test$malo)))
