<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Validator;

class StoreReviewRequest extends FormRequest
{
    /** Annotation types whose payload is a point path. */
    private const STROKE_TYPES = ['pen', 'highlighter', 'eraser', 'line'];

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
            // Points are required per-type in withValidator(); the field
            // itself stays nullable so rectangle/text rows (which carry
            // x/y/width/height or x/y/text instead) validate.
            'annotations.*.stroke_points' => ['nullable', 'array', 'max:500'],
            'annotations.*.stroke_points.*.x' => ['numeric'],
            'annotations.*.stroke_points.*.y' => ['numeric'],
            'annotations.*.color' => ['required', 'string', 'max:7'],
            'annotations.*.thickness' => ['nullable', 'numeric', 'min:0.1', 'max:50'],
            'annotations.*.annotation_type' => ['required', 'in:pen,highlighter,eraser,line,rectangle,text'],
            'annotations.*.x' => ['nullable', 'numeric', 'min:0', 'max:100000'],
            'annotations.*.y' => ['nullable', 'numeric', 'min:0', 'max:100000'],
            'annotations.*.width' => ['nullable', 'numeric', 'min:0', 'max:100000'],
            'annotations.*.height' => ['nullable', 'numeric', 'min:0', 'max:100000'],
            'annotations.*.text' => ['nullable', 'string', 'max:500'],
            'annotations.*.font_size' => ['nullable', 'numeric', 'min:6', 'max:72'],
        ];
    }

    /**
     * Per-type payload requirements (contract v2). Kept out of rules()
     * because they depend on the sibling annotation_type value.
     */
    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $v) {
            $annotations = $this->input('annotations');
            if (!is_array($annotations)) {
                return;
            }

            foreach ($annotations as $i => $ann) {
                if (!is_array($ann)) {
                    continue;
                }
                $type = $ann['annotation_type'] ?? null;
                $points = $ann['stroke_points'] ?? null;

                if (in_array($type, self::STROKE_TYPES, true)) {
                    if (!is_array($points) || count($points) < 1) {
                        $v->errors()->add("annotations.$i.stroke_points", 'Stroke annotations need at least one point.');
                    }
                    if ($type === 'line' && is_array($points) && count($points) !== 2) {
                        $v->errors()->add("annotations.$i.stroke_points", 'A line needs exactly two points.');
                    }
                    if (!isset($ann['thickness'])) {
                        $v->errors()->add("annotations.$i.thickness", 'Stroke annotations need a thickness.');
                    }
                }

                if ($type === 'rectangle') {
                    foreach (['x', 'y', 'width', 'height'] as $field) {
                        if (!isset($ann[$field]) || !is_numeric($ann[$field])) {
                            $v->errors()->add("annotations.$i.$field", 'A rectangle needs a numeric '.$field.'.');
                        }
                    }
                    if (isset($ann['width'], $ann['height'])
                        && is_numeric($ann['width']) && is_numeric($ann['height'])
                        && ((float) $ann['width'] <= 0 || (float) $ann['height'] <= 0)) {
                        $v->errors()->add("annotations.$i.width", 'A rectangle needs a positive width and height.');
                    }
                }

                if ($type === 'text') {
                    foreach (['x', 'y'] as $field) {
                        if (!isset($ann[$field]) || !is_numeric($ann[$field])) {
                            $v->errors()->add("annotations.$i.$field", 'A text note needs a numeric '.$field.' position.');
                        }
                    }
                    if (!isset($ann['text']) || !is_string($ann['text']) || trim($ann['text']) === '') {
                        $v->errors()->add("annotations.$i.text", 'A text note needs text.');
                    }
                }
            }
        });
    }
}
