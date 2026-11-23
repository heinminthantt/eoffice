<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StoreReviewRequest extends FormRequest
{
    public function authorize(): bool
    {
        $document = $this->route('document');
        return $this->user()->can('review', $document);
    }

    public function rules(): array
    {
        return [
            'annotations' => ['required', 'array', 'max:200'],
            'annotations.*.page_number' => ['required', 'integer', 'min:1', 'max:2000'],
            'annotations.*.stroke_points' => ['required', 'array', 'max:500'],
            'annotations.*.color' => ['required', 'string', 'max:7'],
            'annotations.*.thickness' => ['required', 'numeric', 'min:0.1', 'max:50'],
            'annotations.*.annotation_type' => ['required', 'in:pen,highlighter,eraser'],
        ];
    }
}
