import { defineConfig } from 'vitepress'

const repo = 'https://github.com/amisuabdul/swiss-manager-mac'
const site = 'https://amisuabdul.github.io/swiss-manager-mac/'

/**
 * The website moved to Vercel. These pages stay, because the app opens /guide/install and /help/report here:
 * each one sends the reader on to the same page of the new website. So the app needs no change, also version 1.0.0.
 */
const newSite = 'https://swiss-manager-mac.vercel.app'
const renamed: Record<string, string> = {
  'index': '/', 'help/report': '/report', 'help/tested': '/docs/help/which-macs', 'help/troubleshooting': '/docs/help/fix-a-problem'
}
const everyday = ['excel', 'files', 'pawn-menu', 'printing', 'tournament-day', 'update']
function movedTo(page: string) {
  const path = page.replace(/\.md$/, ''), name = path.split('/').pop()!
  return newSite + (renamed[path] ?? (path.startsWith('help/') ? `/docs/${path}`
    : path.startsWith('reference/') ? `/docs/developers/${name}`
    : path.startsWith('guide/') ? `/docs/${everyday.includes(name) ? 'everyday' : 'start'}/${name}` : '/'))
}
export default defineConfig({
  lang: 'en',
  title: 'Swiss-Manager for Mac',
  description: 'For chess arbiters: use Swiss-Manager on your Mac. Free and unofficial. Made by Amisu Abdulsemiu Omotoyosi.',
  base: '/swiss-manager-mac/',
  cleanUrls: true,
  lastUpdated: true,
  transformHead: ({ page }) => [
    ['link', { rel: 'canonical', href: movedTo(page) }],
    ['meta', { 'http-equiv': 'refresh', content: `0; url=${movedTo(page)}` }]
  ],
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
      { text: 'Install', link: '/guide/install' },
      { text: 'How to use it', link: '/guide/first-tournament', activeMatch: '/guide/(?!install)' },
      { text: 'Help', link: '/help/troubleshooting', activeMatch: '/help/' }
    ],
    sidebar: { '/': [
      { text: 'Start here', items: [
        { text: 'What this is', link: '/guide/what-this-is' },
        { text: 'Install', link: '/guide/install' },
        { text: 'Your first tournament', link: '/guide/first-tournament' },
        { text: 'Demo and licence key', link: '/guide/licence' }
      ] },
      { text: 'Everyday use', items: [
        { text: 'Working with Excel', link: '/guide/excel' },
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
        { text: 'Report a problem', link: '/help/report' },
        { text: 'Privacy', link: '/help/privacy' },
        { text: "What's new", link: '/help/whats-new' }
      ] }
    ], '/reference/': [
      { text: 'Back to the guide', link: '/guide/install' },
      { text: 'For developers', items: [
        { text: 'How it works', link: '/reference/how-it-works' },
        { text: 'Files and folders', link: '/reference/files' },
        { text: 'Command line', link: '/reference/command-line' },
        { text: 'Check your download', link: '/reference/verify' },
        { text: 'Several Macs, slow internet', link: '/reference/several-macs' },
        { text: 'Connections', link: '/reference/connections' },
        { text: 'Full test list', link: '/reference/tested' },
        { text: 'Build it yourself', link: '/reference/build' },
        { text: 'Setup protocol', link: '/reference/protocol' },
        { text: 'Author and licences', link: '/reference/about' }
      ] },
      { text: 'Source code on GitHub', link: repo }
    ] },
    footer: {
      message: 'Unofficial: not affiliated with, endorsed by or supported by Swiss-Manager or its author, Heinz Herzog.',
      copyright: 'Made by Amisu Abdulsemiu Omotoyosi. <a href="/swiss-manager-mac/reference/about">Author and licences</a> · <a href="/swiss-manager-mac/reference/how-it-works">For developers</a>'
    }
  }
})
