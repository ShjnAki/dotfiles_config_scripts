<div align="right">
  <a href="#fr">🇫🇷 Français</a> • <a href="#en">🇬🇧 English</a>
</div>

<a id="fr"></a>

# Image Renaming Script

---

# 🇫🇷 Français

## Description

Ce script renomme automatiquement les images d'un dossier en appliquant une normalisation proche de `parameterize` de Ruby on Rails.

Les transformations appliquées sont :

- suppression des accents (`é` → `e`)
- conversion en minuscules
- suppression des caractères spéciaux
- remplacement des espaces et des underscores (`_`) par des tirets (`-`)
- suppression des tirets multiples
- conservation de l'extension d'origine

### Exemple

Avant :

```
Mon Image Été 2025.JPG
Photo_de Vacances.png
Café & Croissant.jpeg
```

Après :

```
mon-image-ete-2025.jpg
photo-de-vacances.png
cafe-croissant.jpeg
```

---

## Extensions supportées

- `.jpg`
- `.jpeg`
- `.png`
- `.webp`
- `.gif`
- `.avif`

---

## Utilisation

```bash
ruby rename_images.rb <dossier>
```

Exemple :

```bash
ruby rename_images.rb ./images
```

Si aucun dossier n'est fourni, le script utilise le dossier courant.

---

## Gestion des conflits

Si un fichier portant déjà le nom cible existe, le renommage est ignoré afin d'éviter tout écrasement.

Exemple :

```
⚠️ conflict   Mon Image.jpg → mon-image.jpg
```

---

## Résumé d'exécution

À la fin de l'exécution, le script affiche :

- le nombre de fichiers renommés
- le nombre de fichiers ignorés

Exemple :

```
✔️ 12 renamed, 3 skipped
```

<div align="right"><a href="#fr">⬆️ Retour en haut</a></div>

---

## <a id="en"></a>

# 🇬🇧 English

## Description

This Ruby script automatically renames image files using a filename normalization similar to Rails' `parameterize` method.

The script performs the following transformations:

- removes accents (`é` → `e`)
- converts filenames to lowercase
- removes special characters
- replaces spaces and underscores (`_`) with hyphens (`-`)
- collapses multiple hyphens into one
- preserves the original file extension

### Example

Before:

```
My Summer Photo.JPG
Vacation_Picture.png
Café & Croissant.jpeg
```

After:

```
my-summer-photo.jpg
vacation-picture.png
cafe-croissant.jpeg
```

---

## Supported extensions

- `.jpg`
- `.jpeg`
- `.png`
- `.webp`
- `.gif`
- `.avif`

---

## Usage

```bash
ruby rename_images.rb <folder>
```

Example:

```bash
ruby rename_images.rb ./images
```

If no folder is provided, the current directory is used.

---

## Conflict handling

If the target filename already exists, the file is skipped to prevent accidental overwriting.

Example:

```
⚠️ conflict   My Image.jpg → my-image.jpg
```

---

## Execution summary

At the end of the process, the script displays:

- the number of renamed files
- the number of skipped files

Example:

```
✔️ 12 renamed, 3 skipped
```

---

## License

Feel free to use, modify, and adapt this script for your own projects.

<div align="right"><a href="#fr">⬆️ Back to Top</a></div>
