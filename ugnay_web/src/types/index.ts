export type Role =
  | 'admin'
  | 'member'
  | 'logistics'
  | 'production'
  | 'marketing'
  | 'microfinance'
  | 'savings'
  | 'UNASSIGNED';

export type MembershipType = 'ASSOCIATE' | 'FULLY_PLEDGED';

export type AccountStatus = 'PENDING' | 'ACTIVE' | 'REJECTED' | 'SUSPENDED';

export type PmesStatus = 'SUBMITTED' | 'APPROVED' | 'REJECTED';

export interface User {
  id: string;
  email: string;
  full_name: string;
  role: Role;
  membership_type?: MembershipType | null;
  status: AccountStatus;
}

export interface ApplicantSummary {
  id: string;
  email: string;
  full_name: string;
  phone: string;
  status: AccountStatus;
  role: Role;
  membership_type?: MembershipType | null;
  created_at: string;
}

export type OcrNameMatchStatus = 'MATCH' | 'PARTIAL' | 'MISMATCH' | 'UNAVAILABLE';

export interface IdOcrSummary {
  detected_id_type?: string | null;
  extracted_name?: string | null;
  extracted_address?: string | null;
  raw_text?: string | null;
  name_match_status: OcrNameMatchStatus;
  name_match_score?: number | null;
}

export interface ApplicantDetail extends ApplicantSummary {
  address: string;
  id_photo_url?: string | null;
  face_photo_url?: string | null;
  id_ocr?: IdOcrSummary | null;
  reviewed_by?: string | null;
  reviewed_at?: string | null;
  rejection_reason?: string | null;
}

export interface PmesApplicationSummary {
  id: string;
  reference_no?: string | null;
  email: string;
  full_name?: string | null;
  schedule_date?: string | null;
  status: PmesStatus;
  created_at?: string | null;
  updated_at?: string | null;
}

export interface PmesApplicantAccount {
  id: string;
  full_name: string;
  email: string;
  phone?: string | null;
  status: AccountStatus;
  role: Role;
  membership_type?: MembershipType | null;
  id_photo_url?: string | null;
  face_photo_url?: string | null;
}

export interface PmesBeneficiary {
  name?: string | null;
  relationship?: string | null;
  birth_date?: string | null;
}

export interface PmesEducationEntry {
  school?: string | null;
  year_graduated?: string | null;
}

export interface PmesEducation {
  college?: PmesEducationEntry | null;
  vocational?: PmesEducationEntry | null;
  secondary?: PmesEducationEntry | null;
  elementary?: PmesEducationEntry | null;
}

export interface PmesIds {
  tin?: string | null;
  pagibig?: string | null;
  sss?: string | null;
  philhealth?: string | null;
  senior_id?: string | null;
  national_id?: string | null;
  other?: string | null;
}

export interface PmesApplicationDetail {
  id: string;
  user_id?: string;
  reference_no?: string | null;
  membership_category?: string | null;
  first_name: string;
  middle_name?: string | null;
  last_name: string;
  email?: string | null;
  phone: string;
  address: string;
  birth_date?: string | null;
  birth_place?: string | null;
  civil_status?: string | null;
  sex?: string | null;
  nationality?: string | null;
  religion?: string | null;
  weight?: string | null;
  height?: string | null;
  occupation?: string | null;
  mother_name?: string | null;
  mother_occupation?: string | null;
  father_name?: string | null;
  father_occupation?: string | null;
  spouse_name?: string | null;
  spouse_occupation?: string | null;
  beneficiaries?: PmesBeneficiary[];
  education?: PmesEducation | null;
  ids?: PmesIds | null;
  schedule_date: string;
  venue?: string | null;
  status: PmesStatus;
  signature_name?: string | null;
  signature_url?: string | null;
  created_at?: string | null;
  updated_at?: string | null;
  reviewed_by?: string | null;
  reviewed_at?: string | null;
  rejection_reason?: string | null;
  applicant?: PmesApplicantAccount | null;
}

export interface PmesPreferenceApplicant {
  application_id: string;
  reference_no?: string | null;
  user_id?: string | null;
  full_name: string;
  email: string;
  phone: string;
  status: string;
}

export interface PmesPreferenceDate {
  date: string;
  label: string;
  count: number;
  is_past: boolean;
  is_most_preferred: boolean;
  applicants: PmesPreferenceApplicant[];
}

export interface PmesSeminarSummary {
  id: string;
  date: string;
  label: string;
  venue: string;
  status: string;
  phase: 'UPCOMING' | 'PAST' | 'CANCELLED' | string;
  attending: number;
  not_attending: number;
  no_response: number;
  total: number;
  can_respond: boolean;
  created_at?: string | null;
}

export interface SeminarParticipant {
  user_id: string;
  full_name: string;
  email: string;
  phone: string;
  responded_at?: string | null;
}

export interface SeminarTotals {
  attending: number;
  not_attending: number;
  no_response: number;
  total: number;
}

export interface SeminarAttendance {
  seminar: PmesSeminarSummary;
  totals: SeminarTotals;
  attending: SeminarParticipant[];
  not_attending: SeminarParticipant[];
  no_response: SeminarParticipant[];
}

export type AnnouncementStatus = 'ACTIVE' | 'EXPIRED';

export interface Announcement {
  id: string;
  title: string;
  body: string;
  expires_at?: string | null;
  status: AnnouncementStatus;
  created_by_name: string;
  created_at: string;
  updated_at: string;
}

export interface DashboardCounts {
  pending?: number | null;
  active?: number | null;
  rejected?: number | null;
  pmes?: number | null;
  seminars?: number | null;
  announcements?: number | null;
}

export type ContributionStatus = 'POSTED' | 'VOIDED';

export interface ContributionRecord {
  id: string;
  receipt_no: string;
  member_id: string;
  member_name: string;
  member_email: string;
  amount: string;
  share_capital: string;
  savings: string;
  united_tulong: string;
  paid_date: string;
  paid_at: string;
  week_start: string;
  week_end: string;
  week_label: string;
  notes?: string | null;
  status: ContributionStatus;
  recorded_by: string;
  recorded_by_name: string;
  recorded_at: string;
  voided_by?: string | null;
  voided_by_name?: string | null;
  voided_at?: string | null;
  void_reason?: string | null;
}

export interface EligibleMemberSummary {
  id: string;
  full_name: string;
  email: string;
  role: Role;
  membership_type?: MembershipType | null;
  current_week_label: string;
  share_capital_total: string;
  savings_total: string;
  united_tulong_total: string;
  total_contributed: string;
  payments_count: number;
  paid_this_week: boolean;
  last_payment_at?: string | null;
}

export interface ContributionCreatePayload {
  member_id: string;
  amount: string;
  paid_date?: string;
  notes?: string;
}
