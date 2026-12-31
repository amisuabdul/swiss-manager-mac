import { defineConfig } from 'vitepress'

const repo = 'https://github.com/amisuabdul/swiss-manager-mac'
const site = 'https://amisuabdul.github.io/swiss-manager-mac/'
export default defineConfig({
  lang: 'en',
  title: 'Swiss-Manager for Mac',
  description: 'Run the Windows chess tournament program Swiss-Manager on your Mac. Free, open source and unofficial. Made by Amisu Abdulsemiu Omotoyosi.',
  base: '/swiss-manager-mac/',
  cleanUrls: true,
  lastUpdated: true,
  sitemap: { hostname: site },
  head: [
    ['link', { rel: 'icon', href: '/swiss-manager-mac/icon.png' }],
    ['meta', { name: 'author', content: 'Amisu Abdulsemiu Omotoyosi' }],
    ['meta', { property: 'og:title', content: 'Swiss-Manager for Mac' }],
    ['meta', { property: 'og:description', content: 'Run the Windows chess program Swiss-Manager on a Mac. Free and unofficial. Made by Amisu Abdulsemiu Omotoyosi.' }],
    ['meta', { property: 'og:image', content: site + 'setup.png' }]
  ],
  themeConfig: {
    logo: '/icon.png',
    search: { provider: 'local' },
    outline: [2, 3],
    nav: [
      { text: 'Guide', link: '/guide/install', activeMatch: '/guide/' },
      { text: 'Help', link: '/help/troubleshooting', activeMatch: '/help/' },
      { text: 'Reference', link: '/reference/how-it-works', activeMatch: '/reference/' },
      { text: '1.0.0', items: [
        { text: "What's new", link: '/reference/whats-new' },
        { text: 'All downloads', link: repo + '/releases' }
      ] }
    ],
    sidebar: [
      { text: 'Start here', items: [
        { text: 'What this is', link: '/guide/what-this-is' },
        { text: 'Install', link: '/guide/install' },
        { text: 'Your first tournament', link: '/guide/first-tournament' },
        { text: 'Demo and licence key', link: '/guide/licence' }
      ] },
      { text: 'Everyday use', items: [
        { text: 'Tournament files', link: '/guide/files' },
        { text: 'Printing and sharing', link: '/guide/printing' },
        { text: 'The pawn menu', link: '/guide/pawn-menu' },
        { text: 'Tournament day checklist', link: '/guide/tournament-day' },
        { text: 'Update, repair, remove', link: '/guide/update' }
      ] },
      { text: 'Help', items: [
        { text: 'Fix a problem', link: '/help/troubleshooting' },
        { text: 'Setup messages', link: '/help/messages' },
        { text: 'Which Macs work', link: '/help/tested' },
        { text: 'Questions', link: '/help/questions' },
        { text: 'Report a problem', link: '/help/report' }
      ] },
      { text: 'Reference', items: [
        { text: 'How it works', link: '/reference/how-it-works' },
        { text: 'Files and folders', link: '/reference/files' },
        { text: 'Command line', link: '/reference/command-line' },
        { text: 'Check your download', link: '/reference/verify' },
        { text: 'Privacy', link: '/reference/privacy' },
        { text: 'Build it yourself', link: '/reference/build' },
        { text: 'Setup protocol', link: '/reference/protocol' },
        { text: "What's new", link: '/reference/whats-new' },
        { text: 'Author and licences', link: '/reference/about' }
      ] }
    ],
    socialLinks: [{ icon: 'github', link: repo }],
    editLink: { pattern: repo + '/edit/main/docs/:path', text: 'Improve this page' },
    footer: {
      message: 'Unofficial: not affiliated with, endorsed by or supported by Swiss-Manager or its author, Heinz Herzog.',
      copyright: 'Made by Amisu Abdulsemiu Omotoyosi. MIT licence.'
    }
  }
})
