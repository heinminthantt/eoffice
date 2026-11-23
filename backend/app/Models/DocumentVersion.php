<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Model;

class DocumentVersion extends Model
{
    use HasFactory;

    protected $table = 'document_versions';

    protected $fillable = [
        'document_id',
        'version_number',
        'original_filename',
        'storage_path',
        'mime_type',
        'file_size',
        'sha256_hash',
        'security_status',
        'uploaded_by',
        'uploaded_at',
        'submitted_at',
    ];

    protected function casts(): array
    {
        return [
            'file_size' => 'integer',
            'version_number' => 'integer',
            'uploaded_at' => 'datetime',
            'submitted_at' => 'datetime',
        ];
    }

    public function document(): BelongsTo
    {
        return $this->belongsTo(Document::class);
    }

    public function uploader(): BelongsTo
    {
        return $this->belongsTo(User::class, 'uploaded_by');
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(DocumentReview::class);
    }

    public function annotations(): HasMany
    {
        return $this->hasMany(ReviewAnnotation::class);
    }

    public function scopeAvailable($query)
    {
        return $query->where('security_status', 'AVAILABLE');
    }
}
