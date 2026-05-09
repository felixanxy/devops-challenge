import React from 'react';

const Console = ({ code }) => {
  return (
    <div className='grid h-1/2 md:h-full flex-grow basis-80'>
      <div className='max-h-full text-white overflow-auto'>
        <p className='p-1 w-full bg-slate-200 text-xs text-slate-800 border-b border-slate-400 sticky top-0'>
          Result
        </p>
        <div className='h-full w-full'>
          <iframe
            srcDoc={code}
            onError={(err) => {
              console.log(err);
            }}
            title='Code Result'
            className='h-full w-full'
          ></iframe>
        </div>
      </div>
    </div>
  );
};

export default Console;
