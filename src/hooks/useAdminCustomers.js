import { useEffect, useState } from 'react';
import { useAuth } from '../context/AuthContext';
import { getSupabaseAdminCustomers } from '../services/supabaseAdminCustomersService';

// Admin customer list.
// - Signed in as a real Supabase admin: loads every customer from Supabase.
// - Demo admin (no Supabase account): falls back to the accounts saved in this browser.
export function useAdminCustomers() {
  const { users, currentUser, authSource } = useAuth();
  const useSupabase = authSource === 'supabase' && currentUser?.role === 'admin';
  const [supabaseCustomers, setSupabaseCustomers] = useState([]);
  const [isLoading, setIsLoading] = useState(useSupabase);
  const [error, setError] = useState('');

  useEffect(() => {
    if (!useSupabase) {
      setIsLoading(false);
      setError('');
      return undefined;
    }

    let cancelled = false;
    setIsLoading(true);
    setError('');

    getSupabaseAdminCustomers()
      .then((customers) => {
        if (cancelled) return;
        setSupabaseCustomers(customers);
      })
      .catch((loadError) => {
        if (cancelled) return;
        console.warn('ShopOra could not load Supabase customers.', loadError);
        setSupabaseCustomers([]);
        setError(loadError instanceof Error ? loadError.message : 'Unable to load customers right now.');
      })
      .finally(() => {
        if (!cancelled) setIsLoading(false);
      });

    return () => {
      cancelled = true;
    };
  }, [useSupabase, currentUser?.id]);

  return {
    customers: useSupabase ? supabaseCustomers : users,
    customersSource: useSupabase ? 'supabase' : 'local',
    isCustomersLoading: useSupabase && isLoading,
    customersError: useSupabase ? error : '',
  };
}
