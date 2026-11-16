# 1. Auditoría: contrastar la documentación con el archivo. Usa todos los datos, pero no
#    mira la relación con ninguna marca de mora (eso queda para después de separar validación).

seccion("1. AUDITORÍA DE LOS DATOS", "¿Lo que dice la documentación coincide con lo que trae el archivo?")

cat(sprintf("Filas: %d | columnas: %d | faltantes: %d | IDs duplicados: %d\n",
            nrow(df), ncol(df), sum(is.na(df)), sum(duplicated(df$ID))))
cat("Encabezado: en el CSV la columna BILL_AMT1 venía como 't' (se corrige al leer).\n")

sub_seccion("Códigos no documentados en las variables sociodemográficas")
print(table(EDUCATION = df$EDUCATION))   # documentados: 1 a 4
print(table(MARRIAGE = df$MARRIAGE))     # documentados: 1 a 3

# Paso a formato cliente-mes: una fila por cliente y mes, para mirar los seis meses juntos.
MESES <- c(abr = 6, may = 5, jun = 4, jul = 3, ago = 2, sep = 1)
col_estado <- function(k) if (k == 1) "PAY_0" else paste0("PAY_", k)
largo <- data.frame(
  mes    = factor(rep(names(MESES), each = nrow(df)), levels = names(MESES)),
  estado = unlist(lapply(MESES, function(k) df[[col_estado(k)]])),
  saldo  = unlist(lapply(MESES, function(k) df[[paste0("BILL_AMT", k)]])),
  limite = rep(df$LIMIT_BAL, length(MESES)))

sub_seccion("Códigos de estado (PAY_) por mes")
print(table(codigo = largo$estado, mes = largo$mes))

sub_seccion("¿De dónde viene cada código? Transiciones julio -> agosto y agosto -> septiembre (3 = 3 o más)")
tope <- function(x) pmin(x, 3)
print(table(julio = tope(df$PAY_3), agosto = tope(df$PAY_2)))
print(table(agosto = tope(df$PAY_2), septiembre = tope(df$PAY_0)))

sub_seccion("Atrasos que saltan dos meses o más de un mes al siguiente (no debería pasar)")
atraso <- sapply(names(MESES), function(m) pmax(largo$estado[largo$mes == m], 0))
saltos <- colMeans(atraso[, -1] - atraso[, -ncol(atraso)] >= 2)
names(saltos) <- paste(names(MESES)[-6], names(MESES)[-1], sep = "->")
print(pct(saltos))

sub_seccion("¿Qué pago describe cada código? % que pagó el total del resumen de ese mes, durante el mes siguiente")
# Código del mes k contra PAY_AMT_(k-1) / BILL_AMT_k. Si la lectura es correcta, -1 paga todo y 2 casi nunca.
perfil <- sapply(MESES[1:5], function(k) {
  b <- df[[paste0("BILL_AMT", k)]]; i <- b > 0
  tapply(df[[paste0("PAY_AMT", k - 1)]][i] >= 0.95 * b[i], df[[col_estado(k)]][i], mean)[c("-2", "-1", "0", "2")]
})
print(matrix(pct(perfil), 4, dimnames = list(codigo = c(-2, -1, 0, 2), mes = names(MESES)[1:5])), quote = FALSE)
cat("=> El estado de junio se conoce recién con el pago de julio; el de septiembre depende de octubre.\n")

sub_seccion("Atrasos sin deuda: código >= 1 en un mes sin resumen que pagar (imposible)")
sin_deuda <- sapply(MESES, function(k) {
  s <- df[[col_estado(k)]] >= 1
  c(atrasos = sum(s), sin_resumen = mean(df[[paste0("BILL_AMT", k)]][s] <= 0))
})
print(rbind(atrasos = sin_deuda[1, ], sin_resumen = pct(sin_deuda[2, ])), quote = FALSE)
s1 <- df$PAY_0 == 1 & df$PAY_2 %in% c(-2, -1)
cat(sprintf("Septiembre, '1' de clientes que en agosto estaban en -2 o -1: %d; sin resumen de septiembre: %s\n",
            sum(s1), pct(mean(df$BILL_AMT1[s1] <= 0))))

sub_seccion("Montos: saldos negativos, por encima del límite y desfase pago/resumen")
print(rbind(saldo_negativo = pct(tapply(largo$saldo < 0, largo$mes, mean)),
            saldo_sobre_limite = pct(tapply(largo$saldo > largo$limite, largo$mes, mean))))
coincide <- function(pago, resumen) mean(df[[pago]] == df[[resumen]] & df[[pago]] > 0)
cat(sprintf("El pago de septiembre coincide con el resumen de agosto: %s | con el de septiembre: %s\n",
            pct(coincide("PAY_AMT1", "BILL_AMT2")), pct(coincide("PAY_AMT1", "BILL_AMT1"))))
