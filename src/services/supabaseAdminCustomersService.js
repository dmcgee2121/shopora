import { isSupabaseConfigured, supabase } from '../lib/supabaseClient';
import { normalizeId } from '../utils/idUtils';

function toCustomer(row) {
  const safeRow = row && typeof row === 'object' ? row : {};
  const savedIds = Array.isArray(safeRow.saved_product_ids) ? safeRow.saved_product_ids : [];

  return {
    id: normalizeId(safeRow.id),
    firstName: safeRow.first_name ?? '',
    lastName: safeRow.last_name ?? '',
    email: safeRow.email ?? '',
    phone: safeRow.phone ?? '',
    role: safeRow.role === 'admin' ? 'admin' : 'customer',
    createdAt: safeRow.created_at ?? null,
    savedProductIds: savedIds.map(normalizeId).filter(Boolean),
  };
}

// Reads every customer profile (and their saved items) for the admin pages.
// Needs the get_admin_customers function from
// supabase/migrations/2026-12-17_admin_live_data_and_inventory.sql.
export async function getSupabaseAdminCustomers() {
  if (!isSupabaseConfigured || !supabase) {
    throw new Error('Supabase is not configured yet.');
  }

  const { data, error } = await supabase.rpc('get_admin_customers');

  if (error) {
    const message = typeof error.message === 'string' ? error.message : '';
    const lower = message.toLowerCase();
    if (lower.includes('admin access required')) {
      throw new Error('This Supabase account is not marked as an admin in public.profiles.');
    }
    if (lower.includes('get_admin_customers')) {
      throw new Error(
        'The live customers list needs the latest Supabase setup. Run supabase/migrations/2026-12-17_admin_live_data_and_inventory.sql.',
      );
    }
    throw new Error(message || 'Unable to load customers right now.');
  }

  return (Array.isArray(data) ? data : []).map(toCustomer).filter((customer) => customer.id);
}
