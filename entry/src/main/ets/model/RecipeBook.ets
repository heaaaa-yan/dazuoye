import { Recipe, validateRecipe } from './CoffeeMachine';

/** Copy all fields explicitly so a recipe editor cannot mutate a saved recipe. */
function copyRecipe(source: Recipe): Recipe {
  const recipe = new Recipe(source.id, source.name, source.subtitle, source.temperature,
    source.strength, source.milk, source.water);
  recipe.cupSize = source.cupSize;
  recipe.foam = source.foam;
  recipe.favorite = source.favorite;
  return recipe;
}

/** Owns custom recipes and their default/favorite relationships. */
export class RecipeBook {
  recipes: Recipe[] = [];
  defaultId: string = '';
  private sequence: number = 0;

  constructor(recipes: Recipe[] = [], defaultId: string = '') {
    recipes.slice(0, 12).forEach((recipe: Recipe) => {
      if (recipe !== null && typeof recipe === 'object' && this.nameError(recipe.name) === '' &&
        validateRecipe(recipe) === '' && !this.recipes.some((item: Recipe) =>
        item.id === recipe.id || item.name === recipe.name.trim())) {
        const item = copyRecipe(recipe);
        item.name = item.name.trim();
        if (typeof item.id !== 'string' || item.id.length === 0) {
          item.id = this.nextId();
        }
        this.recipes.push(item);
      }
    });
    if (this.recipes.some((recipe: Recipe) => recipe.id === defaultId)) {
      this.defaultId = defaultId;
    }
  }

  create(recipe: Recipe): string {
    if (this.recipes.length >= 12) {
      return '最多保存12个配方，请先整理配方本';
    }
    const error = this.check(recipe);
    if (error.length > 0) {
      return error;
    }
    const item = copyRecipe(recipe);
    item.id = this.nextId();
    item.name = item.name.trim();
    const next = this.recipes.map((saved: Recipe) => copyRecipe(saved));
    next.push(item);
    this.recipes = next;
    return '';
  }

  update(id: string, recipe: Recipe): string {
    const original = this.recipes.find((item: Recipe) => item.id === id);
    if (original === undefined) {
      return '这个配方已不存在';
    }
    const error = this.check(recipe, id);
    if (error.length > 0) {
      return error;
    }
    const replacement = copyRecipe(recipe);
    replacement.id = id;
    replacement.name = replacement.name.trim();
    replacement.favorite = original.favorite;
    this.recipes = this.recipes.map((item: Recipe) => item.id === id ? replacement : copyRecipe(item));
    return '';
  }

  remove(id: string): boolean {
    if (!this.recipes.some((recipe: Recipe) => recipe.id === id)) {
      return false;
    }
    this.recipes = this.recipes.filter((recipe: Recipe) => recipe.id !== id)
      .map((recipe: Recipe) => copyRecipe(recipe));
    if (this.defaultId === id) {
      this.defaultId = '';
    }
    return true;
  }

  duplicate(recipe: Recipe): string {
    const nameError = this.nameError(recipe.name);
    if (nameError.length > 0) {
      return nameError;
    }
    const recipeError = validateRecipe(recipe);
    if (recipeError.length > 0) {
      return recipeError;
    }
    const item = copyRecipe(recipe);
    let suffix: string = ' 副本';
    let name: string = item.name.trim().substring(0, 20 - suffix.length) + suffix;
    let index: number = 2;
    while (this.recipes.some((saved: Recipe) => saved.name === name)) {
      suffix = ' 副本' + index;
      name = item.name.trim().substring(0, 20 - suffix.length) + suffix;
      index++;
    }
    item.name = name;
    item.favorite = false;
    return this.create(item);
  }

  toggleFavorite(id: string): boolean {
    const original = this.recipes.find((item: Recipe) => item.id === id);
    if (original === undefined) {
      return false;
    }
    const replacement = copyRecipe(original);
    replacement.favorite = !replacement.favorite;
    this.recipes = this.recipes.map((item: Recipe) => item.id === id ? replacement : copyRecipe(item));
    return true;
  }

  setDefault(id: string): boolean {
    if (id === '' || this.recipes.some((recipe: Recipe) => recipe.id === id)) {
      this.defaultId = id;
      return true;
    }
    return false;
  }

  find(id: string): Recipe | undefined {
    const recipe = this.recipes.find((item: Recipe) => item.id === id);
    return recipe === undefined ? undefined : copyRecipe(recipe);
  }

  sorted(): Recipe[] {
    const favorites: Recipe[] = [];
    const others: Recipe[] = [];
    this.recipes.forEach((recipe: Recipe) => {
      if (recipe.favorite) {
        favorites.push(copyRecipe(recipe));
      } else {
        others.push(copyRecipe(recipe));
      }
    });
    return favorites.concat(others);
  }

  private nameError(name: string): string {
    if (typeof name !== 'string' || name.trim().length === 0) {
      return '请为配方取一个名字';
    }
    if (name.trim().length > 20) {
      return '配方名称最多20个字';
    }
    if (/[\u0000-\u001f\u007f]/.test(name)) {
      return '配方名称不能包含换行或控制字符';
    }
    return '';
  }

  private check(recipe: Recipe, excludedId: string = ''): string {
    const nameError = this.nameError(recipe.name);
    if (nameError.length > 0) {
      return nameError;
    }
    if (this.recipes.some((item: Recipe) => item.id !== excludedId && item.name === recipe.name.trim())) {
      return '已有同名配方，请换一个名字';
    }
    return validateRecipe(recipe);
  }

  private nextId(): string {
    this.sequence++;
    let id: string = 'custom-' + Date.now().toString() + '-' + this.sequence.toString();
    while (this.recipes.some((recipe: Recipe) => recipe.id === id)) {
      this.sequence++;
      id = 'custom-' + Date.now().toString() + '-' + this.sequence.toString();
    }
    return id;
  }
}
