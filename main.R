library(readr)
library(DBI)
library(RPostgres)
library(fs)
library(zip)

zip_file <- "D:/Politechnika/BD/Project/cocktails_csv.zip"
unzip_dir <- "D:/Politechnika/BD/Project/cocktails_csv"
dir_create(unzip_dir)
unzip(zip_file, exdir = unzip_dir)

df_cocktails <- read_csv(file.path(unzip_dir, "cocktails.csv"))           
df_ingredients <- read_csv(file.path(unzip_dir, "ingredients.csv"))       
df_cocktail_ingredients <- read_csv(file.path(unzip_dir, "cocktail_ingredients.csv"))
df_categories <- read_csv(file.path(unzip_dir, "categories.csv"))     
df_cocktail_categories <- read_csv(file.path(unzip_dir, "cocktail_categories.csv"))   
df_alcoholic_types <- read_csv(file.path(unzip_dir, "alcoholic_types.csv"))   
df_cocktail_metadata <- read_csv(file.path(unzip_dir, "cocktail_metadata.csv"))     

con <- dbConnect(
    RPostgres::Postgres(),
    dbname = "cocktails_db1",  
    host = "localhost",
    port = 5432,
    user = "postgres",
    password = "123321"
)

dbWriteTable(con, "cocktails", df_cocktails, overwrite = TRUE, row.names = FALSE)
dbWriteTable(con, "ingredients", df_ingredients, overwrite = TRUE, row.names = FALSE)
dbWriteTable(con, "cocktail_ingredients", df_cocktail_ingredients, overwrite = TRUE, row.names = FALSE)
dbWriteTable(con, "categories", df_categories, overwrite = TRUE, row.names = FALSE)
dbWriteTable(con, "cocktail_categories", df_cocktail_categories, overwrite = TRUE, row.names = FALSE)
dbWriteTable(con, "alcoholic_types", df_alcoholic_types, overwrite = TRUE, row.names = FALSE)
dbWriteTable(con, "cocktail_metadata", df_cocktail_metadata, overwrite = TRUE, row.names = FALSE)

# Klucze główne
dbExecute(con, "ALTER TABLE cocktails ADD PRIMARY KEY (cocktail_id)")
dbExecute(con, "ALTER TABLE ingredients ADD PRIMARY KEY (ingredient_id)")
dbExecute(con, "ALTER TABLE cocktail_ingredients ADD PRIMARY KEY (cocktail_ingredient_id)")
dbExecute(con, "ALTER TABLE categories ADD PRIMARY KEY (category_id)")
dbExecute(con, "ALTER TABLE cocktail_categories ADD PRIMARY KEY (cocktail_category_id)")
dbExecute(con, "ALTER TABLE alcoholic_types ADD PRIMARY KEY (alcoholic_type_id)")
dbExecute(con, "ALTER TABLE cocktail_metadata ADD PRIMARY KEY (cocktail_id)")

# Klucze obce (relacje)
dbExecute(con, "ALTER TABLE cocktail_ingredients ADD FOREIGN KEY (cocktail_id) REFERENCES cocktails(cocktail_id)")
dbExecute(con, "ALTER TABLE cocktail_ingredients ADD FOREIGN KEY (ingredient_id) REFERENCES ingredients(ingredient_id)")
dbExecute(con, "ALTER TABLE cocktail_categories ADD FOREIGN KEY (cocktail_id) REFERENCES cocktails(cocktail_id)")
dbExecute(con, "ALTER TABLE cocktail_categories ADD FOREIGN KEY (category_id) REFERENCES categories(category_id)")
dbExecute(con, "ALTER TABLE cocktails ADD FOREIGN KEY (alcoholic_type_id) REFERENCES alcoholic_types(alcoholic_type_id)")
dbExecute(con, "ALTER TABLE cocktail_metadata ADD FOREIGN KEY (cocktail_id) REFERENCES cocktails(cocktail_id)")

# Widoki SQL

# 1. Koktajle z kategoriami
dbExecute(con, "
CREATE OR REPLACE VIEW vw_cocktails_with_categories AS
SELECT 
    c.cocktail_id,
    c.cocktail_name,
    c.glass,
    cat.category_name
FROM cocktails c
JOIN cocktail_categories cc 
    ON c.cocktail_id = cc.cocktail_id
JOIN categories cat 
    ON cc.category_id = cat.category_id;
")

# 2. Koktajle ze składnikami
dbExecute(con, "
CREATE OR REPLACE VIEW vw_cocktails_with_ingredients AS
SELECT 
    c.cocktail_id,
    c.cocktail_name,
    i.ingredient_name,
    ci.measure
FROM cocktails c
JOIN cocktail_ingredients ci 
    ON c.cocktail_id = ci.cocktail_id
JOIN ingredients i 
    ON ci.ingredient_id = i.ingredient_id;

")

# 3. Liczba składników przypadających na koktajl
dbExecute(con, "
CREATE OR REPLACE VIEW vw_ingredient_count_per_cocktail AS
SELECT 
    c.cocktail_id,
    c.cocktail_name,
    COUNT(ci.ingredient_id) AS ingredient_count
FROM cocktails c
LEFT JOIN cocktail_ingredients ci 
    ON c.cocktail_id = ci.cocktail_id
GROUP BY c.cocktail_id, c.cocktail_name;

")

# 4. Koktajle w największych szklankach
dbExecute(con, "
CREATE OR REPLACE VIEW vw_cocktails_in_largest_glasses AS
SELECT 
    cocktail_id,
    cocktail_name,
    glass
FROM cocktails
WHERE LOWER(glass) IN ('highball glass', 'collins glass', 'hurricane glass', 'pint glass');

")

# 5. Koktajle z pełnymi instrukcjami i liczbą składników
dbExecute(con, "
CREATE OR REPLACE VIEW vw_cocktail_details AS
SELECT
    c.cocktail_id,
    c.cocktail_name,
    c.glass,
    c.instructions,
    COUNT(ci.ingredient_id) AS ingredient_count
FROM cocktails c
LEFT JOIN cocktail_ingredients ci
    ON c.cocktail_id = ci.cocktail_id
GROUP BY c.cocktail_id, c.cocktail_name, c.glass, c.instructions;
")

# 6. Najczęściej używane składniki
dbExecute(con, "
CREATE OR REPLACE VIEW vw_most_used_ingredients AS
SELECT
    i.ingredient_id,
    i.ingredient_name,
    COUNT(ci.cocktail_id) AS times_used
FROM ingredients i
JOIN cocktail_ingredients ci
    ON i.ingredient_id = ci.ingredient_id
GROUP BY i.ingredient_id, i.ingredient_name;
")

# Analizy SQL

# 1. Top 10 koktajli z największą liczbą składników
dbGetQuery(
    con, "
SELECT 
    c.cocktail_name,
    COUNT(ci.ingredient_id) AS ingredient_count
FROM cocktails c
JOIN cocktail_ingredients ci 
    ON c.cocktail_id = ci.cocktail_id
GROUP BY c.cocktail_id, c.cocktail_name
ORDER BY ingredient_count DESC
LIMIT 10;
")


# 2. Liczba koktajli w każdej kategorii
dbGetQuery(
    con, "
SELECT 
    cat.category_name,
    COUNT(cc.cocktail_id) AS cocktail_count
FROM categories cat
LEFT JOIN cocktail_categories cc 
    ON cat.category_id = cc.category_id
GROUP BY cat.category_id, cat.category_name
ORDER BY cocktail_count DESC;

")


# 3. Koktajle z największą liczbą kategorii
dbGetQuery(
    con, "
SELECT 
    c.cocktail_name,
    COUNT(cc.category_id) AS category_count
FROM cocktails c
JOIN cocktail_categories cc 
    ON c.cocktail_id = cc.cocktail_id
GROUP BY c.cocktail_id, c.cocktail_name
ORDER BY category_count DESC
LIMIT 10;
")


# 4. Średnia liczba składników w zależności od kategorii
dbGetQuery(
    con, "
SELECT 
    cat.category_name,
    ROUND(AVG(ingredient_counts.ingredient_count), 2) AS avg_ingredients
FROM categories cat
JOIN cocktail_categories cc 
    ON cat.category_id = cc.category_id
JOIN (
    SELECT 
        cocktail_id,
        COUNT(ingredient_id) AS ingredient_count
    FROM cocktail_ingredients
    GROUP BY cocktail_id
) AS ingredient_counts
    ON cc.cocktail_id = ingredient_counts.cocktail_id
GROUP BY cat.category_id, cat.category_name
ORDER BY avg_ingredients DESC;
")


# 5. Najdłuższe instrukcje przygotowania
dbGetQuery(
    con, "
SELECT 
    cocktail_name,
    LENGTH(instructions) AS instruction_length
FROM cocktails
WHERE instructions IS NOT NULL
ORDER BY instruction_length DESC
LIMIT 10;
")


# 6. Najczęściej używane typy szklanek
dbGetQuery(
    con, "
SELECT 
    glass,
    COUNT(*) AS cocktail_count
FROM cocktails
WHERE glass IS NOT NULL
GROUP BY glass
ORDER BY cocktail_count DESC;

")


# 7. Składniki, które najczęściej występują razem z innymi
dbGetQuery(
    con, "
SELECT 
    i.ingredient_name,
    COUNT(DISTINCT ci2.ingredient_id) AS different_partners
FROM cocktail_ingredients ci1
JOIN cocktail_ingredients ci2
    ON ci1.cocktail_id = ci2.cocktail_id
    AND ci1.ingredient_id <> ci2.ingredient_id
JOIN ingredients i
    ON ci1.ingredient_id = i.ingredient_id
GROUP BY i.ingredient_id, i.ingredient_name
ORDER BY different_partners DESC
LIMIT 10;

")

# Analizy w R
library(dplyr)

cocktails <- dbReadTable(con, "cocktails")
ingredients <- dbReadTable(con, "ingredients")
cocktail_ingredients <- dbReadTable(con, "cocktail_ingredients")
categories <- dbReadTable(con, "categories")
cocktail_categories <- dbReadTable(con, "cocktail_categories")
alcoholic_types <- dbReadTable(con, "alcoholic_types")
cocktail_metadata <- dbReadTable(con, "cocktail_metadata")

# 1. Które kategorie mają koktajle z największą liczbą składników?
ingredients_per_cocktail <- cocktail_ingredients %>%
    group_by(cocktail_id) %>%
    summarise(ingredient_count = n(), .groups = "drop")
category_ingredients <- cocktail_categories %>%
    inner_join(ingredients_per_cocktail, by = "cocktail_id") %>%
    inner_join(categories, by = "category_id")
category_ingredients %>%
    group_by(cocktail_name) %>%
    summarise(avg_ingredients = mean(ingredient_count), .groups = "drop") %>%
    arrange(desc(avg_ingredients))

# 2. Które składniki są najczęściej używane?
cocktail_ingredients %>%
    group_by(ingredient_id) %>%
    summarise(times_used = n(), .groups = "drop") %>%
    inner_join(ingredients, by = "ingredient_id") %>%
    select(ingredient_name, times_used) %>%
    arrange(desc(times_used))

# 3. Jak zmienia się długość instrukcji w zależności od kategorii?
cocktails_instr <- cocktails %>%
    filter(!is.na(instructions)) %>%
    mutate(instr_length = nchar(instructions))
instr_by_category <- cocktails_instr %>%
    inner_join(cocktail_categories, by = "cocktail_id") %>%
    inner_join(categories, by = "category_id")
instr_by_category %>%
    group_by(cocktail_name.x) %>%
    summarise(
        avg_length = mean(instr_length),
        max_length = max(instr_length),
        min_length = min(instr_length),
        .groups = "drop"
    ) %>%
    arrange(desc(avg_length))

# 4. Które szklanki są używane do najbardziej „złożonych” koktajli?
ingredients_per_cocktail <- cocktail_ingredients %>%
    count(cocktail_id, name = "ingredient_count")

cocktails %>%
    inner_join(ingredients_per_cocktail, by = "cocktail_id") %>%
    group_by(glass) %>%
    summarise(
        avg_ingredients = mean(ingredient_count),
        cocktail_count = n(),
        .groups = "drop"
    ) %>%
    arrange(desc(avg_ingredients))

# 5. Najrzadsze składniki
rare_ingredients <- cocktail_ingredients %>%
    count(ingredient_id, name = "cocktail_count") %>%
    inner_join(ingredients, by = "ingredient_id") %>%
    arrange(cocktail_count)
head(rare_ingredients, 10)

# 6. Kategorie z największą różnorodnością składników
cocktail_categories %>%
    inner_join(cocktail_ingredients, by = "cocktail_id") %>%
    group_by(category_id) %>%
    summarise(unique_ingredients = n_distinct(ingredient_id), .groups = "drop") %>%
    inner_join(categories, by = "category_id") %>%
    select(category_name, unique_ingredients) %>%
    arrange(desc(unique_ingredients))

# 7. Czy dłuższe instrukcje oznaczają więcej składników?
cocktails %>%
    filter(!is.na(instructions)) %>%
    mutate(instr_length = nchar(instructions)) %>%
    inner_join(ingredients_per_cocktail, by = "cocktail_id") %>%
    summarise(
        correlation = cor(instr_length, ingredient_count)
    )

# cocktails %>%
#     filter(!is.na(instructions)) %>%
#     mutate(instr_length = nchar(instructions)) %>%
#     inner_join(ingredients_per_cocktail, by = "cocktail_id") %>%
#     select(cocktail_name, instr_length, ingredient_count) %>%
#     arrange(desc(instr_length))

# 8. Czy drinki IBA są bardziej złożone?
ingredients_per_cocktail <- cocktail_ingredients %>%
    count(cocktail_id, name = "ingredient_count")

cocktails %>%
    inner_join(cocktail_metadata, by = "cocktail_id") %>%
    inner_join(ingredients_per_cocktail, by = "cocktail_id") %>%
    mutate(
        is_iba = ifelse(!is.na(iba_category) & iba_category != "None", "IBA", "Non-IBA")
    ) %>%
    group_by(is_iba) %>%
    summarise(
        avg_ingredients = mean(ingredient_count),
        cocktail_count = n(),
        .groups = "drop"
    )

# 9. Struktura bazy według typu alkoholowego
ingredients_per_cocktail <- cocktail_ingredients %>%
    count(cocktail_id, name = "ingredient_count")

cocktails %>%
    inner_join(alcoholic_types, by = "alcoholic_type_id") %>%
    left_join(ingredients_per_cocktail, by = "cocktail_id") %>%
    mutate(instr_length = nchar(instructions)) %>%
    group_by(alcoholic_type_name) %>%
    summarise(
        cocktail_count = n(),
        avg_ingredients = mean(ingredient_count, na.rm = TRUE),
        avg_instruction_length = mean(instr_length, na.rm = TRUE),
        .groups = "drop"
    ) %>%
    arrange(desc(cocktail_count))

# 10. Czy koktajle z wideo mają bardziej rozbudowane instrukcje?

cocktails %>%
    inner_join(cocktail_metadata, by = "cocktail_id") %>%
    filter(!is.na(instructions)) %>%
    mutate(
        has_video = ifelse(!is.na(video_url) & video_url != "None", "Video", "No Video"),
        instr_length = nchar(instructions)
    ) %>%
    group_by(has_video) %>%
    summarise(
        avg_instruction_length = mean(instr_length),
        cocktail_count = n(),
        .groups = "drop"
    )

# * Ile koktajli dodano / zmodyfikowano na przestrzeni lat
cocktails_over_time_month <- cocktail_metadata %>%
    filter(!is.na(date_modified)) %>%
    mutate(
        datemodified = as.Date(date_modified),
        year_month = format(datemodified, "%Y-%m")
    ) %>%
    group_by(year_month) %>%
    summarise(cocktail_count = n(), .groups = "drop") %>%
    arrange(year_month)

library(ggplot2)
ggplot(cocktails_over_time_month,
       aes(x = as.Date(paste0(year_month, "-01")), y = cocktail_count)) +
    geom_line(size = 1.2) +  # Zwiększenie grubości linii
    geom_point(size = 3) +   # Zwiększenie rozmiaru kropek
    labs(
        title = "Liczba koktajli dodanych / zmodyfikowanych w czasie (miesięcznie)",
        x = "Data",
        y = "Liczba koktajli"
    ) +
    theme_minimal() +
    theme(
        plot.title = element_text(hjust = 0.5, size = 14, face = "bold"),  # Wyśrodkowanie i powiększenie tytułu
        axis.title = element_text(size = 12),  # Powiększenie tytułów osi
        axis.text = element_text(size = 10),   # Powiększenie etykiet na osiach
        legend.title = element_text(size = 11), # Jeśli używasz legendy
        legend.text = element_text(size = 10)   # Jeśli używasz legendy
    )
dbDisconnect(con)

