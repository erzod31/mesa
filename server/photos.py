"""Compatibility entry point: retains references without downloading photos."""
from .online_photos import online_recipe_data


def hydrate_photos(recipe, *, skip_urls=None):
    normalized = online_recipe_data(recipe)
    if skip_urls and 'photos' in normalized:
        normalized['photos'] = [
            p for p in normalized['photos']
            if p.get('url') not in skip_urls
        ]
    recipe.clear()
    recipe.update(normalized)
