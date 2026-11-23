<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StoreDepartmentRequest extends FormRequest
{
    public function authorize(): bool
    {
        // Departments moved to the system gate — reviewers 403 here.
        return $this->user()->can('access-system');
    }

    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'max:255'],
            'code' => ['required', 'string', 'max:50', 'unique:departments,code'],
            'sort_order' => ['required', 'integer', 'min:0'],
        ];
    }
}
