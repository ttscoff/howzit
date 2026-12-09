# frozen_string_literal: true

require 'spec_helper'
require 'timeout'

describe 'StringUtils' do
  describe '#render_named_placeholders' do
    before do
      Howzit.named_arguments = {}
    end

    it 'preserves ${VAR} syntax when variable is not defined' do
      str = 'echo ${MY_VAR}'.dup
      str.render_named_placeholders
      expect(str).to eq('echo ${MY_VAR}')
    end

    it 'preserves ${VAR} syntax for multiple undefined variables' do
      str = 'echo ${VAR1} and ${VAR2}'.dup
      str.render_named_placeholders
      expect(str).to eq('echo ${VAR1} and ${VAR2}')
    end

    it 'replaces ${VAR} with value when variable is defined' do
      Howzit.named_arguments = { 'MY_VAR' => 'hello' }
      str = 'echo ${MY_VAR}'.dup
      str.render_named_placeholders
      expect(str).to eq('echo hello')
    end

    it 'uses default value when variable is not defined but default is provided' do
      str = 'echo ${MY_VAR:default_value}'.dup
      str.render_named_placeholders
      expect(str).to eq('echo default_value')
    end

    it 'replaces variable when defined even if default is provided' do
      Howzit.named_arguments = { 'MY_VAR' => 'actual_value' }
      str = 'echo ${MY_VAR:default_value}'.dup
      str.render_named_placeholders
      expect(str).to eq('echo actual_value')
    end

    it 'preserves ${VAR} in bash script blocks' do
      script = <<~SCRIPT
        #!/bin/bash
        echo "The value is ${ENV_VAR}"
        echo "Another ${OTHER_VAR}"
      SCRIPT
      str = script.dup
      str.render_named_placeholders
      expect(str).to eq(script)
    end

    it 'handles mixed defined and undefined variables' do
      Howzit.named_arguments = { 'DEFINED_VAR' => 'value1' }
      str = 'echo ${DEFINED_VAR} and ${UNDEFINED_VAR}'.dup
      str.render_named_placeholders
      expect(str).to eq('echo value1 and ${UNDEFINED_VAR}')
    end

    it 'handles nil named_arguments gracefully' do
      Howzit.named_arguments = nil
      str = 'echo ${MY_VAR}'.dup
      expect { str.render_named_placeholders }.not_to raise_error
      expect(str).to eq('echo ${MY_VAR}')
    end
  end

  describe '#render_arguments' do
    before do
      Howzit.named_arguments = {}
      Howzit.arguments = nil
    end

    it 'preserves ${VAR} syntax through render_arguments' do
      str = 'echo ${BASH_VAR}'.dup
      result = str.render_arguments
      expect(result).to eq('echo ${BASH_VAR}')
    end
  end

  describe '#metadata' do
    before do
      Howzit.named_arguments = {}
    end

    it 'parses MultiMarkdown-style metadata up to first blank line' do
      text = <<~META
        author: Note Author
        license: MIT

        This is the rest of the file.
        author: Should not override
      META

      meta = text.metadata
      expect(meta['author']).to eq('Note Author')
      expect(meta['license']).to eq('MIT')
    end

    it 'parses YAML front matter when starting with ---' do
      text = <<~META
        ---
        author: Brett Terpstra
        license: MIT
        ---

        # Title
      META

      meta = text.metadata
      expect(meta['author']).to eq('Brett Terpstra')
      expect(meta['license']).to eq('MIT')
    end

    it 'returns empty hash when there is no metadata' do
      text = "Just some content\nWithout metadata\n"
      meta = text.metadata
      expect(meta).to eq({})
    end
  end

  describe '#split_line' do
    it 'returns an empty string instead of nil when the input is empty' do
      parts = ''.split_line(20)

      expect(parts).to eq(['', ''])
      expect(parts[1]).to be_a(String)
    end

    it 'returns two strings when hard-breaking a word' do
      parts = 'abcdefghij'.split_line(4)

      expect(parts).to eq(%w[abcd efghij])
      expect(parts).to all(be_a(String))
    end

    it 'returns two strings when the width is past the end of a short word' do
      parts = 'in'.split_line(3)

      expect(parts).to all(be_a(String))
      expect(parts[1]).not_to be_nil
    end
  end

  describe '#wrap' do
    let(:checklist) do
      <<~TEXT.chomp
        - [ ] The EdDSA key matching SUPublicEDKey is in the login keychain
        - [ ] Keychain profile Developer-notarytool exists (`xcrun notarytool store-credentials`)
        - [ ] The default AWS credentials can write to s3://abyss.designheresy.com/nvalt/
      TEXT
    end

    it 'wraps a bullet to the indent of the marker' do
      text = '- confirm the signing identity is installed'

      expect(text.wrap(20)).to eq("- confirm the\n  signing identity is\n  installed")
    end

    it 'does not raise for narrow widths on an @before checklist' do
      (1..10).each do |width|
        expect { checklist.wrap(width) }.not_to raise_error
      end
    end

    it 'does not raise for a 20-column frame (cols - 4)' do
      expect { checklist.wrap(20 - 4) }.not_to raise_error
      expect { checklist.wrap(20) }.not_to raise_error

      wrapped = checklist.wrap(20).gsub(/\s+/, '')
      expect(wrapped).to include('SUPublicEDKey')
      expect(wrapped).to include('s3://abyss.designheresy.com/nvalt/')
    end

    it 'finishes when the width is not positive' do
      expect do
        Timeout.timeout(2) do
          checklist.wrap(0)
          checklist.wrap(-4)
        end
      end.not_to raise_error
    end
  end
end
