import { h } from 'vue'
import DefaultTheme from 'vitepress/theme-without-fonts'
import './style.css'

export default {
  extends: DefaultTheme,
  Layout: () => h(DefaultTheme.Layout, null, {
    'doc-after': () => h('p', { class: 'made-by' }, [
      'Made by Amisu Abdulsemiu Omotoyosi. Unofficial, and not connected to the author of Swiss-Manager. ',
      h('a', { href: '/swiss-manager-mac/reference/how-it-works' }, 'For developers')
    ])
  })
}
