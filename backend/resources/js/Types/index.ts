export interface User {
  id: number;
  public_id: string;
  name: string;
  email: string;
  role: 'admin' | 'uploader';
  department: Department | null;
}

export interface Department {
  id: number;
  name: string;
  code: string;
  sort_order?: number;
  is_active?: boolean;
}

export interface Category {
  id: number;
  name: string;
  code: string;
  sort_order: number;
  is_active: boolean;
}

export interface DocumentVersion {
  id: number;
  version_number: number;
  original_filename: string;
  storage_path: string;
  mime_type: string;
  file_size: number;
  sha256_hash: string;
  security_status: string;
  uploaded_at: string;
  submitted_at: string | null;
}

export interface Document {
  id: number;
  public_id: string;
  document_number: string;
  title: string;
  department_id: number;
  category_id: number;
  uploader_id: number;
  status: 'DRAFT' | 'SUBMITTED' | 'UNDER_REVIEW' | 'REVIEWED';
  current_version_id: number | null;
  submitted_at: string | null;
  created_at: string;
  department?: Department;
  category?: Category;
  uploader?: User;
  current_version?: DocumentVersion;
  versions?: DocumentVersion[];
  read_by_me?: boolean;
  deleted_at?: string | null;
}

export interface Annotation {
  id?: number;
  page_number: number;
  x: number | null;
  y: number | null;
  width: number | null;
  height: number | null;
  stroke_points: Array<{x: number; y: number}>;
  pressure: number[] | null;
  color: string;
  thickness: number;
  annotation_type: 'pen' | 'highlighter' | 'eraser';
}

export interface NotificationItem {
  id: number;
  public_id: string;
  type: string;
  title: string;
  message: string;
  is_read: boolean;
  read_at: string | null;
  created_at: string;
  document?: Document;
}