export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "17.1"
  }
  public: {
    Tables: {
      app_settings: {
        Row: {
          owner_id: string
          value: NonNullable<Json>
        }
        ComputedFields: never
        Insert: {
          owner_id?: string
          value?: NonNullable<Json>
        }
        Update: {
          owner_id?: string
          value?: NonNullable<Json>
        }
        Relationships: []
      }
      bill_items: {
        Row: {
          bill_id: string
          cost_paise: number
          discount_paise: number
          id: string
          line_total_paise: number
          owner_id: string
          product_id: string
          product_name: string
          qty_milli: number
          rate_paise: number
          tax_bp: number
          tax_paise: number
          taxable_paise: number
          unit: string
        }
        ComputedFields: never
        Insert: {
          bill_id: string
          cost_paise: number
          discount_paise?: number
          id?: string
          line_total_paise: number
          owner_id?: string
          product_id: string
          product_name: string
          qty_milli: number
          rate_paise: number
          tax_bp?: number
          tax_paise?: number
          taxable_paise: number
          unit: string
        }
        Update: {
          bill_id?: string
          cost_paise?: number
          discount_paise?: number
          id?: string
          line_total_paise?: number
          owner_id?: string
          product_id?: string
          product_name?: string
          qty_milli?: number
          rate_paise?: number
          tax_bp?: number
          tax_paise?: number
          taxable_paise?: number
          unit?: string
        }
        Relationships: [
          {
            foreignKeyName: "bill_items_bill_id_fkey"
            columns: ["bill_id"]
            isOneToOne: false
            referencedRelation: "bills"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "bill_items_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
        ]
      }
      bill_sequences: {
        Row: {
          fy: string
          last_no: number
          owner_id: string
        }
        ComputedFields: never
        Insert: {
          fy: string
          last_no?: number
          owner_id?: string
        }
        Update: {
          fy?: string
          last_no?: number
          owner_id?: string
        }
        Relationships: []
      }
      bills: {
        Row: {
          bill_date: string
          bill_no: string
          cancel_reason: string | null
          cancelled_at: string | null
          created_at: string
          customer_id: string
          discount_paise: number
          due_date: string | null
          fy: string
          id: string
          notes: string
          owner_id: string
          paid_paise: number
          round_off_paise: number
          status: string
          subtotal_paise: number
          tax_paise: number
          total_paise: number
        }
        ComputedFields: never
        Insert: {
          bill_date?: string
          bill_no: string
          cancel_reason?: string | null
          cancelled_at?: string | null
          created_at?: string
          customer_id: string
          discount_paise?: number
          due_date?: string | null
          fy: string
          id?: string
          notes?: string
          owner_id?: string
          paid_paise?: number
          round_off_paise?: number
          status?: string
          subtotal_paise: number
          tax_paise?: number
          total_paise: number
        }
        Update: {
          bill_date?: string
          bill_no?: string
          cancel_reason?: string | null
          cancelled_at?: string | null
          created_at?: string
          customer_id?: string
          discount_paise?: number
          due_date?: string | null
          fy?: string
          id?: string
          notes?: string
          owner_id?: string
          paid_paise?: number
          round_off_paise?: number
          status?: string
          subtotal_paise?: number
          tax_paise?: number
          total_paise?: number
        }
        Relationships: [
          {
            foreignKeyName: "bills_customer_id_fkey"
            columns: ["customer_id"]
            isOneToOne: false
            referencedRelation: "customers"
            referencedColumns: ["id"]
          },
        ]
      }
      customers: {
        Row: {
          address: string
          area: string
          created_at: string
          credit_limit_paise: number
          gstin: string
          id: string
          is_active: boolean
          name: string
          notes: string
          opening_balance_paise: number
          owner_id: string
          phone: string
          shop_name: string
        }
        ComputedFields: never
        Insert: {
          address?: string
          area?: string
          created_at?: string
          credit_limit_paise?: number
          gstin?: string
          id?: string
          is_active?: boolean
          name: string
          notes?: string
          opening_balance_paise?: number
          owner_id?: string
          phone?: string
          shop_name?: string
        }
        Update: {
          address?: string
          area?: string
          created_at?: string
          credit_limit_paise?: number
          gstin?: string
          id?: string
          is_active?: boolean
          name?: string
          notes?: string
          opening_balance_paise?: number
          owner_id?: string
          phone?: string
          shop_name?: string
        }
        Relationships: []
      }
      error_log: {
        Row: {
          area: string | null
          at: string
          id: string
          message: string | null
          owner_id: string
          stack: string | null
        }
        ComputedFields: never
        Insert: {
          area?: string | null
          at?: string
          id?: string
          message?: string | null
          owner_id?: string
          stack?: string | null
        }
        Update: {
          area?: string | null
          at?: string
          id?: string
          message?: string | null
          owner_id?: string
          stack?: string | null
        }
        Relationships: []
      }
      payment_allocations: {
        Row: {
          amount_paise: number
          bill_id: string
          id: string
          is_void: boolean
          owner_id: string
          payment_id: string
        }
        ComputedFields: never
        Insert: {
          amount_paise: number
          bill_id: string
          id?: string
          is_void?: boolean
          owner_id?: string
          payment_id: string
        }
        Update: {
          amount_paise?: number
          bill_id?: string
          id?: string
          is_void?: boolean
          owner_id?: string
          payment_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "payment_allocations_bill_id_fkey"
            columns: ["bill_id"]
            isOneToOne: false
            referencedRelation: "bills"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "payment_allocations_payment_id_fkey"
            columns: ["payment_id"]
            isOneToOne: false
            referencedRelation: "payments"
            referencedColumns: ["id"]
          },
        ]
      }
      payments: {
        Row: {
          amount_paise: number
          created_at: string
          customer_id: string
          id: string
          is_void: boolean
          mode: string
          notes: string
          owner_id: string
          paid_on: string
          reference: string
          void_reason: string | null
        }
        ComputedFields: never
        Insert: {
          amount_paise: number
          created_at?: string
          customer_id: string
          id?: string
          is_void?: boolean
          mode?: string
          notes?: string
          owner_id?: string
          paid_on?: string
          reference?: string
          void_reason?: string | null
        }
        Update: {
          amount_paise?: number
          created_at?: string
          customer_id?: string
          id?: string
          is_void?: boolean
          mode?: string
          notes?: string
          owner_id?: string
          paid_on?: string
          reference?: string
          void_reason?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "payments_customer_id_fkey"
            columns: ["customer_id"]
            isOneToOne: false
            referencedRelation: "customers"
            referencedColumns: ["id"]
          },
        ]
      }
      products: {
        Row: {
          brand: string
          category: string
          created_at: string
          gst_rate_bp: number
          hsn: string
          id: string
          is_active: boolean
          mrp_paise: number
          name: string
          owner_id: string
          pack_size_milli: number
          purchase_price_paise: number
          reorder_level_milli: number
          selling_price_paise: number
          stock_milli: number
          unit: string
        }
        ComputedFields: never
        Insert: {
          brand?: string
          category?: string
          created_at?: string
          gst_rate_bp?: number
          hsn?: string
          id?: string
          is_active?: boolean
          mrp_paise?: number
          name: string
          owner_id?: string
          pack_size_milli?: number
          purchase_price_paise?: number
          reorder_level_milli?: number
          selling_price_paise?: number
          stock_milli?: number
          unit?: string
        }
        Update: {
          brand?: string
          category?: string
          created_at?: string
          gst_rate_bp?: number
          hsn?: string
          id?: string
          is_active?: boolean
          mrp_paise?: number
          name?: string
          owner_id?: string
          pack_size_milli?: number
          purchase_price_paise?: number
          reorder_level_milli?: number
          selling_price_paise?: number
          stock_milli?: number
          unit?: string
        }
        Relationships: []
      }
      profiles: {
        Row: {
          avatar_url: string
          created_at: string
          display_name: string
          id: string
        }
        ComputedFields: never
        Insert: {
          avatar_url?: string
          created_at?: string
          display_name?: string
          id: string
        }
        Update: {
          avatar_url?: string
          created_at?: string
          display_name?: string
          id?: string
        }
        Relationships: []
      }
      purchase_items: {
        Row: {
          cost_paise: number
          id: string
          line_total_paise: number
          owner_id: string
          product_id: string
          purchase_id: string
          qty_milli: number
        }
        ComputedFields: never
        Insert: {
          cost_paise: number
          id?: string
          line_total_paise: number
          owner_id?: string
          product_id: string
          purchase_id: string
          qty_milli: number
        }
        Update: {
          cost_paise?: number
          id?: string
          line_total_paise?: number
          owner_id?: string
          product_id?: string
          purchase_id?: string
          qty_milli?: number
        }
        Relationships: [
          {
            foreignKeyName: "purchase_items_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "purchase_items_purchase_id_fkey"
            columns: ["purchase_id"]
            isOneToOne: false
            referencedRelation: "purchases"
            referencedColumns: ["id"]
          },
        ]
      }
      purchases: {
        Row: {
          created_at: string
          id: string
          invoice_no: string
          notes: string
          owner_id: string
          paid_paise: number
          purchase_date: string
          status: string
          supplier_id: string | null
          total_paise: number
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          invoice_no?: string
          notes?: string
          owner_id?: string
          paid_paise?: number
          purchase_date?: string
          status?: string
          supplier_id?: string | null
          total_paise?: number
        }
        Update: {
          created_at?: string
          id?: string
          invoice_no?: string
          notes?: string
          owner_id?: string
          paid_paise?: number
          purchase_date?: string
          status?: string
          supplier_id?: string | null
          total_paise?: number
        }
        Relationships: [
          {
            foreignKeyName: "purchases_supplier_id_fkey"
            columns: ["supplier_id"]
            isOneToOne: false
            referencedRelation: "suppliers"
            referencedColumns: ["id"]
          },
        ]
      }
      stock_movements: {
        Row: {
          created_at: string
          id: string
          owner_id: string
          product_id: string
          qty_delta_milli: number
          reason: string
          ref_id: string | null
          ref_type: string | null
          type: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          owner_id?: string
          product_id: string
          qty_delta_milli: number
          reason?: string
          ref_id?: string | null
          ref_type?: string | null
          type: string
        }
        Update: {
          created_at?: string
          id?: string
          owner_id?: string
          product_id?: string
          qty_delta_milli?: number
          reason?: string
          ref_id?: string | null
          ref_type?: string | null
          type?: string
        }
        Relationships: [
          {
            foreignKeyName: "stock_movements_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
        ]
      }
      suppliers: {
        Row: {
          address: string
          created_at: string
          gstin: string
          id: string
          is_active: boolean
          name: string
          notes: string
          opening_payable_paise: number
          owner_id: string
          phone: string
        }
        ComputedFields: never
        Insert: {
          address?: string
          created_at?: string
          gstin?: string
          id?: string
          is_active?: boolean
          name: string
          notes?: string
          opening_payable_paise?: number
          owner_id?: string
          phone?: string
        }
        Update: {
          address?: string
          created_at?: string
          gstin?: string
          id?: string
          is_active?: boolean
          name?: string
          notes?: string
          opening_payable_paise?: number
          owner_id?: string
          phone?: string
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      reallocate_payments: { Args: { cid: string }; Returns: undefined }
      restore_wholesale_backup: { Args: { backup: Json }; Returns: Json }
      wholesale_action: {
        Args: { action: string; payload: Json }
        Returns: Json
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {},
  },
} as const
