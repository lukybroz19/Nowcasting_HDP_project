# =============================================================================
# Nowcasting růstu HDP České republiky pomocí měsíčních ukazatelů
# Autor: Lukáš Brož
#
# Otázka: Zpřesňují měsíční ukazatele (průmyslová produkce, maloobchodní tržby,
#         indikátor ekonomického sentimentu) odhad aktuálního růstu HDP
#         oproti modelu, který vychází jen z minulého vývoje HDP?
#
# Postup:
#   1. stažení dat z Eurostatu
#   2. převod měsíčních ukazatelů na čtvrtletí a výpočet temp růstu
#   3. odhad dvou modelů: AR(1) a bridge model
#   4. predikce ex post 2015–2026 (rozšiřující se okno) a srovnání RMSE
# =============================================================================

library(tidyverse)   # úprava dat (dplyr, tidyr), grafy (ggplot2), data (lubridate)
library(eurostat)    # stahování dat přímo z databáze Eurostatu


# -----------------------------------------------------------------------------
# 1. DATA
# -----------------------------------------------------------------------------

# --- HDP: reálný mezičtvrtletní růst v %, sezónně a kalendářně očištěný -------
hdp_q <- get_eurostat("namq_10_gdp",
                      filters = list(geo = "CZ",
                                     na_item = "B1GQ",          # HDP
                                     unit = "CLV_PCH_PRE",      # reálný růst q/q v %
                                     s_adj = "SCA"))            # sezónně očištěno

hdp_q <- hdp_q |>
  drop_na(values) |>
  select(time, values) |>
  filter(time >= as.Date("2000-01-01")) |>
  rename(rust_hdp_q = values, datum = time)


# --- Průmyslová produkce: měsíční index (2021 = 100) --------------------------
prumysl_raw <- get_eurostat("sts_inpr_m",
                            filters = list(geo = "CZ",
                                           nace_r2 = "B-D"))   # průmysl celkem

prumysl_m <- prumysl_raw |>
  filter(unit == "I21", s_adj == "SCA") |>                     # index, očištěno
  drop_na(values) |>
  select(time, values) |>
  filter(time >= as.Date("2000-01-01")) |>
  rename(prumysl = values, datum = time)

# z měsíců na čtvrtletí (průměr indexu), pak růst q/q v %
prumysl_q <- prumysl_m |>
  mutate(datum = floor_date(datum, "quarter")) |>              # měsíc -> začátek čtvrtletí
  group_by(datum) |>
  summarize(prumysl = mean(prumysl)) |>
  mutate(rust_prumysl_q = 100 * (prumysl / lag(prumysl) - 1))


# --- Maloobchodní tržby: objem (stálé ceny), měsíční index --------------------
maloobchod_raw <- get_eurostat("sts_trtu_m",
                               filters = list(geo = "CZ",
                                              nace_r2 = "G47"))  # maloobchod bez aut

maloobchod_m <- maloobchod_raw |>
  filter(indic_bt == "VOL_SLS", unit == "I21", s_adj == "SCA") |>  # objem, ne obrat
  drop_na(values) |>
  select(time, values) |>
  filter(time >= as.Date("2000-01-01")) |>
  rename(maloobchod = values, datum = time)

maloobchod_q <- maloobchod_m |>
  mutate(datum = floor_date(datum, "quarter")) |>
  group_by(datum) |>
  summarize(maloobchod = mean(maloobchod)) |>
  mutate(rust_maloobchod_q = 100 * (maloobchod / lag(maloobchod) - 1))


# --- Indikátor ekonomického sentimentu (ESI), index kolem 100 -----------------
sentiment_raw <- get_eurostat("ei_bssi_m_r2",
                              filters = list(geo = "CZ"))

sentiment_m <- sentiment_raw |>
  filter(indic == "BS-ESI-I", s_adj == "SA") |>
  drop_na(values) |>
  select(time, values) |>
  filter(time >= as.Date("2000-01-01")) |>
  rename(sentiment = values, datum = time)

# sentiment nemá trend -> používáme úroveň (čtvrtletní průměr) i její změnu
sentiment_q <- sentiment_m |>
  mutate(datum = floor_date(datum, "quarter")) |>
  group_by(datum) |>
  summarize(sentiment = mean(sentiment)) |>
  mutate(zmena_sentiment_q = sentiment - lag(sentiment))


# --- Spojení do jedné tabulky --------------------------------------------------
# full_join ponechá i poslední čtvrtletí, kde HDP ještě není zveřejněné
data_q <- hdp_q |>
  full_join(prumysl_q, by = "datum") |>
  full_join(maloobchod_q, by = "datum") |>
  full_join(sentiment_q, by = "datum") |>
  arrange(datum) |>
  select(datum, rust_hdp_q, rust_prumysl_q, rust_maloobchod_q,
         sentiment, zmena_sentiment_q) |>
  mutate(rust_hdp_lag = lag(rust_hdp_q))                       # růst HDP v minulém čtvrtletí


# -----------------------------------------------------------------------------
# 2. MODELY (odhad na celém vzorku)
# -----------------------------------------------------------------------------

# Rok 2020 (covid) je z odhadu vyřazen: extrémní propad a odraz zkreslují
# vztahy mezi proměnnými (mj. stlačí koeficient u minulého HDP k nule).
data_adj <- data_q |> filter(year(datum) != 2020)

# AR(1): růst HDP vysvětlený jen minulým růstem (srovnávací model)
model_ar <- lm(rust_hdp_q ~ rust_hdp_lag, data = data_adj)

# Bridge model: minulý růst HDP + měsíční ukazatele
model_bridge <- lm(rust_hdp_q ~ rust_hdp_lag + rust_prumysl_q + rust_maloobchod_q +
                     sentiment + zmena_sentiment_q,
                   data = data_adj)

summary(model_ar)
summary(model_bridge)
# Odhady byly nezávisle ověřeny v programu EViews (shoda koeficientů).


# --- Graf: vztah průmyslu a HDP -------------------------------------------------
ggplot(data_adj, aes(x = rust_prumysl_q, y = rust_hdp_q)) +
  geom_point() +
  geom_smooth(method = "lm") +
  labs(x = "růst průmyslové produkce q/q (%)",
       y = "růst HDP q/q (%)",
       title = "Průmyslová produkce a HDP (2000–2026, bez roku 2020)")
ggsave("graf_prumysl_hdp.png", width = 8, height = 5)


# --- Graf: skutečnost vs. model (uvnitř vzorku) --------------------------------
data_adj <- data_adj |>
  mutate(fitted = predict(model_bridge, newdata = data_adj))

ggplot(data_adj, aes(x = datum)) +
  geom_line(aes(y = rust_hdp_q, color = "Skutečnost")) +
  geom_line(aes(y = fitted, color = "Bridge model")) +
  labs(x = NULL, y = "růst HDP q/q (%)", color = NULL,
       title = "Bridge model uvnitř vzorku")
ggsave("graf_fitted.png", width = 9, height = 5)


# -----------------------------------------------------------------------------
# 3. PREDIKCE EX POST (rozšiřující se okno)
# -----------------------------------------------------------------------------
# Pro každé čtvrtletí od 2015Q1: odhadni oba modely jen na datech do
# předchozího čtvrtletí a předpověz růst HDP. Pak se posuň o čtvrtletí dál.

ctvrtleti <- data_q |>
  filter(datum >= as.Date("2015-01-01"), !is.na(rust_hdp_q)) |>
  pull(datum)

vysledky <- tibble()

for (i in seq_along(ctvrtleti)) {
  d <- ctvrtleti[i]

  # data dostupná před čtvrtletím d (bez covidu)
  trenink <- data_q |> filter(datum < d, year(datum) != 2020)
  # předpovídané čtvrtletí
  test <- data_q |> filter(datum == d)

  m_ar <- lm(rust_hdp_q ~ rust_hdp_lag, data = trenink)
  m_br <- lm(rust_hdp_q ~ rust_hdp_lag + rust_prumysl_q + rust_maloobchod_q +
               sentiment + zmena_sentiment_q, data = trenink)

  vysledky <- bind_rows(vysledky, tibble(
    datum       = d,
    skutecnost  = test$rust_hdp_q,
    pred_ar     = predict(m_ar, newdata = test),
    pred_bridge = predict(m_br, newdata = test)
  ))
}

# --- Přesnost: RMSE (rok 2020 vyřazen z hodnocení) ----------------------------
vysledky |>
  filter(year(datum) != 2020) |>
  summarize(
    rmse_ar     = sqrt(mean((skutecnost - pred_ar)^2)),
    rmse_bridge = sqrt(mean((skutecnost - pred_bridge)^2))
  )

# --- Graf: predikce ex post ------------------------------------------------------
vysledky |>
  filter(year(datum) != 2020) |>
  ggplot(aes(x = datum)) +
  geom_line(aes(y = skutecnost, color = "Skutečnost"), linewidth = 1) +
  geom_line(aes(y = pred_ar, color = "AR(1)")) +
  geom_line(aes(y = pred_bridge, color = "Bridge model")) +
  labs(title = "Nowcast růstu HDP ČR: predikce ex post 2015–2026",
       x = NULL, y = "mezičtvrtletní růst (%)", color = NULL)
ggsave("nowcast_graf.png", width = 9, height = 5)
