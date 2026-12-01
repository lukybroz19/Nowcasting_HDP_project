# Nowcasting růstu HDP České republiky

Odhad HDP za uplynulé čtvrtletí zveřejňuje Český statistický úřad přibližně měsíc po jeho skončení. Měsíční údaje o průmyslové produkci, maloobchodních tržbách či ekonomickém sentimentu jsou však k dispozici výrazně dříve. Cílem projektu je ověřit, zda lze z těchto údajů růst HDP spolehlivě odhadnout ještě před jeho zveřejněním.

## Data

Data jsou stahována přímo z databáze Eurostatu prostřednictvím balíčku `eurostat` v prostředí R, takže výsledky lze kdykoliv aktualizovat opětovným spuštěním skriptu. Použity jsou sezónně očištěné řady reálného růstu HDP, průmyslové produkce, objemu maloobchodních tržeb a indikátoru ekonomického sentimentu za období 2000–2026. Měsíční ukazatele jsou převedeny na čtvrtletní průměry.

## Metoda

Srovnávány jsou dva modely. Model AR(1) odhaduje růst HDP pouze na základě jeho vývoje v předchozím čtvrtletí a slouží jako měřítko. Bridge model k němu přidává uvedené měsíční ukazatele. Přesnost obou modelů je ověřena predikcí ex post: pro každé čtvrtletí od roku 2015 je model odhadnut pouze na datech, která by byla v daném okamžiku k dispozici, a předpovídá následující čtvrtletí.

Rok 2020 je z odhadu vyřazen. Pandemický propad a následný odraz zkreslovaly vztahy mezi proměnnými natolik, že při ponechání covidových pozorování s dummy proměnnými klesl koeficient u minulého růstu HDP prakticky k nule. Dummy proměnná totiž ošetří pouze samotné čtvrtletí, nikoli extrémní hodnotu, která se o čtvrtletí později objevuje jako zpožděná vysvětlující proměnná.

## Výsledky

Bridge model dosahuje přibližně o 15 % nižší chyby predikce než model AR(1) (RMSE 0,484 oproti 0,573 p. b.). Měsíční ukazatele tedy obsahují informaci o aktuálním vývoji ekonomiky, kterou samotný minulý vývoj HDP nezachycuje.

![Predikce ex post](nowcast_graf.png)

Největší odchylky se objevují v roce 2017, kdy modely výrazně podcenily růst HDP, a v období po pandemii v roce 2021. Rok 2017 časově odpovídá ukončení kurzového závazku ČNB, který se mohl do skutečné aktivity promítnout jinak než do sledovaných ukazatelů. Tato hypotéza zatím nebyla ověřena.

## Omezení a další postup

Predikce vychází z dnešních, již revidovaných dat a předpokládá znalost všech měsíců daného čtvrtletí, výsledky proto představují spíše horní hranici přesnosti v reálném čase. Model rovněž nezachycuje zahraniční poptávku, což je u otevřené české ekonomiky podstatné omezení. Dalším krokem je nowcast s neúplným čtvrtletím a doplnění rychlých ukazatelů, jako je spotřeba elektřiny či průmyslová produkce Německa.

---
Lukáš Brož
