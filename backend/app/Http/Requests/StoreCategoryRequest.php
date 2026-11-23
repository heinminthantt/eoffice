<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StoreCategoryRequest extends FormRequest
{
    public function authorize(): bool
    {
        // Categories live under the access-admin route group — use that gate
        // (the same pattern StoreDepartmentRequest uses for access-system), so
        // the request and its routes can never drift apart. The gate also
        // requires is_active, which a bare isAdmin() check did not.
        return $this->user()->can('access-admin');
    }

    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'max:255'],
            'code' => ['required', 'string', 'max:50', 'unique:categories,code'],
            'sort_order' => ['required', 'integer', 'min:0'],
        ];
    }
}
