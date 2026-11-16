# 3. Modelos, ajustados solo con entrenamiento: logit de referencia y scorecard clásico.

seccion("3. MODELOS", "¿Qué aprende cada modelo y tiene sentido de negocio?")

sub_seccion("3.1 Logit de referencia: columnas originales disponibles a fin de junio, tal como vienen")
logit <- glm(reformulate(ORIGINALES, "malo"), data = train, family = binomial)
print(round(summary(logit)$coefficients[, c(1, 4)], 6))

sub_seccion("3.2 Scorecard: IV de cada variable candidata (tramos armados en entrenamiento)")
sc <- ajustar_scorecard(train, VARS, "malo", categoricas = "estado_jun")
print(data.frame(variable = names(sc$iv), descripcion = DESCRIPCION[names(sc$iv)],
                 tramos = sapply(sc$tablas[names(sc$iv)], nrow), IV = round(sc$iv, 3),
                 en_modelo = names(sc$iv) %in% sc$sel, row.names = NULL))
if (length(sc$sin_signo)) cat("Salieron por coeficiente negativo:", sc$sin_signo, "\n")

sub_seccion("Coeficientes del logit sobre WoE (deberían ser positivos y cercanos a 1)")
print(round(summary(sc$modelo)$coefficients[, 1:2], 3))

sub_seccion("Tarjeta de puntos (600 puntos = odds 50 a 1, PDO = 20)")
print(sc$tarjeta, row.names = FALSE)

# Chequeo obligatorio: la suma de la tarjeta reproduce Offset + Factor x predicción lineal.
p_tr <- puntuar(sc, train)
dif  <- max(abs(p_tr$puntaje - (OFFSET + FACTOR * predict(sc$modelo, type = "link"))))
cat(sprintf("\nChequeo tarjeta vs. modelo: diferencia máxima = %.2e puntos\n", dif))
stopifnot(dif < 1e-6)
