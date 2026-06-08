/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{vue,js}'],
  theme: {
    extend: {
      fontFamily: {
        sans: ['Inter Variable', 'Inter', 'sans-serif'],
      },
      colors: {
        brand: {
          DEFAULT: '#3ECBFF',
          soft: '#5FD4FF',
          deep: '#22B8F0',
        },
        panel: '#0B0E13',
        surface: '#10141B',
      },
      boxShadow: {
        panel: '0 24px 60px -12px rgba(0,0,0,0.65), 0 0 0 1px rgba(255,255,255,0.04) inset',
        thumb: '0 4px 14px rgba(0,0,0,0.55), 0 1px 0 rgba(255,255,255,0.4) inset',
      },
    },
  },
  plugins: [],
};
