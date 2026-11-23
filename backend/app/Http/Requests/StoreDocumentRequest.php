<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StoreDocumentRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()->can('create', \App\Models\Document::class);
    }

    public function rules(): array
    {
        return [
            'title' => ['required', 'string', 'max:255'],
            'category_id' => [
                'required',
                'integer',
                \Illuminate\Validation\Rule::exists('categories', 'id')->where(fn ($q) => $q->where('is_active', true)),
            ],
            'department_id' => [
                // Ignored server-side (forced to uploader's dept); nullable so
                // updated clients can stop sending it while old ones keep working.
                'nullable',
                'integer',
                \Illuminate\Validation\Rule::exists('departments', 'id')->where(fn ($q) => $q->where('is_active', true)),
            ],
            'pdf_file' => ['required', 'file', 'mimes:pdf', 'max:51200'],
        ];
    }

    public function messages(): array
    {
        return [
            'pdf_file.max' => 'The PDF file must not exceed 50MB.',
            'pdf_file.mimes' => 'Only PDF files are allowed.',
        ];
    }
}
