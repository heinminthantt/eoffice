<?php

namespace App\Http\Controllers;

use App\Http\Requests\StoreCategoryRequest;
use App\Models\Category;
use Illuminate\Http\Request;
use Inertia\Inertia;

class CategoryController extends Controller
{
    public function index()
    {
        $categories = Category::orderBy('sort_order')->get();

        return Inertia::render('Admin/Categories/Index', [
            'categories' => $categories,
        ]);
    }

    public function store(StoreCategoryRequest $request)
    {
        Category::create($request->validated());

        return redirect()->route('admin.categories.index')
            ->with('message', 'Category created successfully.');
    }

    public function update(Request $request, Category $category)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'code' => ['required', 'string', 'max:50', "unique:categories,code,{$category->id}"],
            'sort_order' => ['required', 'integer', 'min:0'],
            'is_active' => ['required', 'boolean'],
        ]);

        $category->update($validated);

        return redirect()->route('admin.categories.index')
            ->with('message', 'Category updated successfully.');
    }

    public function destroy(Request $request, Category $category)
    {
        $inUse = \App\Models\Document::where('category_id', $category->id)->count();

        if ($inUse > 0) {
            return back()->withErrors([
                'error' => "Cannot delete “{$category->name}”: {$inUse} document(s) still use this category. Deactivate it instead.",
            ]);
        }

        $category->delete();

        return redirect()->route('admin.categories.index')
            ->with('message', 'Category deleted.');
    }
}
