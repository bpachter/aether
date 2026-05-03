import katex from 'katex'

interface MathBlockProps {
  math: string
  display?: boolean
  className?: string
}

export default function MathBlock({ math, display = true, className }: MathBlockProps) {
  const html = katex.renderToString(math, {
    displayMode: display,
    throwOnError: false,
    strict: false,
  })

  return (
    <div
      className={className}
      dangerouslySetInnerHTML={{ __html: html }}
    />
  )
}
