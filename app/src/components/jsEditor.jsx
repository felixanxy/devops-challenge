import { javascript } from "@codemirror/lang-javascript";
import { langs } from "@uiw/codemirror-extensions-langs";
import { draculaInit } from "@uiw/codemirror-theme-dracula";
import ReactCodeMirror from "@uiw/react-codemirror";
import React from "react";
import { tags as t } from "@lezer/highlight";

const JsEditor = () => {
  return (
    <div className="grid h-[100%] flex-grow basis-80">
      <div className="max-h-full bg-black rounded-t-xl text-white overflow-auto">
        <p className="p-2 w-full text-sm text-slate-400 top-0 z-10">
          CSS Editor
        </p>
        <ReactCodeMirror
          theme={draculaInit({
            settings: {
              caret: "#c6c6c6",
              fontFamily: "monospace",
              background: "transparent",
            },
            styles: [{ tag: t.comment, color: "#6272a4" }],
          })}
          lang={javascript}
          extensions={[langs.javascript()]}
          height="100%"
          className="h-full"
        />
      </div>
    </div>
  );
};

export default JsEditor;
