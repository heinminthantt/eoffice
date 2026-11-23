<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Model;

class DocumentReview extends Model
{
    use HasFactory;

    protected $table = 'document_reviews';

    protected $fillable = [
        'document_id',
        'document_version_id',
        'reviewer_id',
        'reviewed_pdf_path',
        'reviewed_pdf_hash',
        'reviewed_pdf_status',
        'annotation_count',
        'started_at',
        'saved_at',
    ];

    protected function casts(): array
    {
        return [
            'started_at' => 'datetime',
            'saved_at' => 'datetime',
            'annotation_count' => 'integer',
        ];
    }

    public function document(): BelongsTo
    {
        return $this->belongsTo(Document::class);
    }

    public function documentVersion(): BelongsTo
    {
        return $this->belongsTo(DocumentVersion::class);
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewer_id');
    }

    public function annotations(): HasMany
    {
        return $this->hasMany(ReviewAnnotation::class);
    }
}
