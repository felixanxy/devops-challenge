import ReactCodeMirror from '@uiw/react-codemirror';
import React from 'react';
import { draculaInit } from '@uiw/codemirror-theme-dracula';
import { html } from '@codemirror/lang-html';
import { css } from '@codemirror/lang-css';
import { javascript } from '@codemirror/lang-javascript';
import { langs } from '@uiw/codemirror-extensions-langs';
import { tags as t } from '@lezer/highlight';

const HtmlEditor = ({ onChange, code }) => {
  return (
    <div className='grid h-[100%] flex-grow basis-80'>
      <div className='max-h-full bg-slate-800 text-white overflow-auto'>
        <p className='p-1 bg-slate-800 z-10 w-full text-sm text-slate-400 sticky top-0'>
          Editor
        </p>
        <ReactCodeMirror
          value={code}
          theme={draculaInit({
            settings: {
              caret: '#c6c6c6',
              fontFamily: 'monospace',
              background: 'transparent',
            },
            styles: [{ tag: t.comment, color: '#6272a4' }],
          })}
          lang={[html, css, javascript]}
          extensions={[langs.html(), langs.css(), langs.javascript()]}
          className='h-full'
          onChange={onChange}
        />
      </div>
    </div>
  );
};

export default HtmlEditor;
