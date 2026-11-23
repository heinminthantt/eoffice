<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Model;

class ReviewAnnotation extends Model
{
    use HasFactory;

    protected $fillable = [
        'document_version_id',
        'document_review_id',
        'reviewer_id',
        'page_number',
        'x',
        'y',
        'width',
        'height',
        'stroke_points',
        'pressure',
        'color',
        'thickness',
        'annotation_type',
        'text',
        'font_size',
    ];

    protected function casts(): array
    {
        return [
            'stroke_points' => 'array',
            'pressure' => 'array',
            'x' => 'decimal:4',
            'y' => 'decimal:4',
            'width' => 'decimal:4',
            'height' => 'decimal:4',
            'thickness' => 'decimal:2',
            'font_size' => 'decimal:2',
            'page_number' => 'integer',
        ];
    }

    public function documentVersion(): BelongsTo
    {
        return $this->belongsTo(DocumentVersion::class);
    }

    public function documentReview(): BelongsTo
    {
        return $this->belongsTo(DocumentReview::class);
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewer_id');
    }
}
