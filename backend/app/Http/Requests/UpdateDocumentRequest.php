<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class UpdateDocumentRequest extends FormRequest
{
    public function authorize(): bool
    {
        $document = $this->route('document');
        return $this->user()->can('update', $document);
    }

    public function rules(): array
    {
        return [
            'title' => ['sometimes', 'string', 'max:255'],
            'category_id' => [
                'sometimes',
                'integer',
                \Illuminate\Validation\Rule::exists('categories', 'id')->where(fn ($q) => $q->where('is_active', true)),
            ],
            'department_id' => [
                'sometimes',
                'integer',
                \Illuminate\Validation\Rule::exists('departments', 'id')->where(fn ($q) => $q->where('is_active', true)),
            ],
            'pdf_file' => ['sometimes', 'file', 'mimes:pdf', 'max:51200'],
        ];
    }
}
